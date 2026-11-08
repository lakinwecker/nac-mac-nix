#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

POOL_MOUNT=${POOL_MOUNT:-/mnt/backup}
CACHE_DIR=${CACHE_DIR:-$POOL_MOUNT/nix-cache}
KEY_NAME=${KEY_NAME:-trunkie-cache-1}
PASSWORD_STORE_DIR=${PASSWORD_STORE_DIR:-$HOME/passwords/pass}
PASS_SECRET=${PASS_SECRET:-lakin.ca/nix-cache/$KEY_NAME/secret-key}
PASS_PUBLIC=${PASS_PUBLIC:-lakin.ca/nix-cache/$KEY_NAME/public-key}
BUILD_JOBS=${BUILD_JOBS:-2}
BUILD_CORES=${BUILD_CORES:-8}
export PASSWORD_STORE_DIR

nix_cmd=(nix --extra-experimental-features 'nix-command flakes')
inhibit=(systemd-inhibit --what=idle --who=cache.sh --why "NixOS build in progress")

usage() {
  cat >&2 <<EOF
Usage: $0 <command> [args...]

  init             Create the nix-cache subvolume on the pool and
                   nix-cache-info. Generates the signing key pair into the
                   password store if it is not there yet. Safe to re-run.
  push <host>...   Build each host's toplevel and copy its closure, signed,
                   into $CACHE_DIR. At most \$BUILD_JOBS ($BUILD_JOBS) derivations
                   build at once, each using up to \$BUILD_CORES ($BUILD_CORES) threads.
  key              Print the public key clients must trust.

Keys live in the password store ($PASSWORD_STORE_DIR):
  $PASS_SECRET
  $PASS_PUBLIC

The pool must already be open (./backup.sh open).
EOF
  exit 1
}

require_open() {
  mountpoint -q "$POOL_MOUNT" || {
    echo "ERROR: pool is not mounted at $POOL_MOUNT. Run './backup.sh open' first." >&2
    exit 1
  }
}

KEY_DIR=""
private_tmpdir() {
  if [ -z "$KEY_DIR" ]; then
    KEY_DIR=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/cache-sh.XXXXXX")
    chmod 700 "$KEY_DIR"
    trap 'rm -rf "$KEY_DIR"' EXIT
  fi
}

generate_keys() {
  private_tmpdir
  nix-store --generate-binary-cache-key "$KEY_NAME" "$KEY_DIR/new.sec" "$KEY_DIR/new.pub"
  pass insert -m "$PASS_SECRET" <"$KEY_DIR/new.sec" >/dev/null
  pass insert -m "$PASS_PUBLIC" <"$KEY_DIR/new.pub" >/dev/null
  echo "Stored new key pair as $PASS_SECRET and $PASS_PUBLIC"
}

cmd_init() {
  require_open
  if [ ! -d "$CACHE_DIR" ]; then
    sudo btrfs subvolume create "$CACHE_DIR"
  fi
  sudo chown "$(id -u):$(id -g)" "$CACHE_DIR"
  chmod 755 "$CACHE_DIR"
  printf 'StoreDir: /nix/store\nWantMassQuery: 1\nPriority: 30\n' >"$CACHE_DIR/nix-cache-info"
  if ! pass show "$PASS_SECRET" >/dev/null 2>&1; then
    generate_keys
  fi
  echo "Cache ready at $CACHE_DIR"
  cmd_key
}

cmd_key() {
  pass show "$PASS_PUBLIC"
}

cmd_push() {
  [ $# -ge 1 ] || usage
  require_open
  [ -s "$CACHE_DIR/nix-cache-info" ] || {
    echo "ERROR: $CACHE_DIR is not initialised. Run '$0 init' first." >&2
    exit 1
  }
  private_tmpdir
  printf '%s' "$(pass show "$PASS_SECRET")" >"$KEY_DIR/sec"
  for host in "$@"; do
    echo "==> Building ${host}"
    "${inhibit[@]}" "${nix_cmd[@]}" build \
      ".#nixosConfigurations.${host}.config.system.build.toplevel" \
      -o "result-${host}" \
      --max-jobs "$BUILD_JOBS" --cores "$BUILD_CORES"
    local out
    out=$(readlink -f "result-${host}")
    echo "==> Pushing ${host} (${out})"
    "${nix_cmd[@]}" copy \
      --to "file://${CACHE_DIR}?compression=zstd&parallel-compression=true&secret-key=${KEY_DIR}/sec" \
      "$out"
  done
  du -sh "$CACHE_DIR"
}

[ $# -ge 1 ] || usage
command="$1"; shift
case "$command" in
  init) cmd_init "$@" ;;
  push) cmd_push "$@" ;;
  key)  cmd_key "$@" ;;
  *) usage ;;
esac
