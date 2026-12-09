{ pkgs, lib, ... }:
let
  # Trusted devices skip per-profile authorization prompts on every connect.
  trustedDevices = {
    "MOMENTUM 4" = "80:C3:BA:62:0F:62";
    "MOMENTUM TW 4" = "80:C3:BA:6C:91:8D";
    "MX Master 3S" = "DE:6A:6A:F8:14:82";
    "MX Master 3S (roach)" = "DE:6A:6A:F8:14:83";
    "Xbox Wireless Controller" = "44:16:22:47:6A:EA";
  };

  trustedNamePrefixes = [ "Steam Ctrl" ];

  trustDevices = pkgs.writeShellScript "bluetooth-trust-devices" ''
    export PATH=${lib.makeBinPath [ pkgs.systemd pkgs.coreutils pkgs.gnugrep ]}

    trust() {
      mac="$1"; label="$2"
      node="dev_$(echo "$mac" | tr 'a-f:' 'A-F_')"
      # Trust is per-adapter; trunkie has two radios.
      paths=$(busctl tree org.bluez --list 2>/dev/null | grep -E "/$node$" || true)
      if [ -z "$paths" ]; then
        echo "$label ($mac) not paired on this host — skipping"
        return 0
      fi
      for path in $paths; do
        busctl set-property org.bluez "$path" org.bluez.Device1 Trusted b true \
          && echo "trusted $label at $path"
      done
    }

    trustByName() {
      prefix="$1"
      for path in $(busctl tree org.bluez --list 2>/dev/null | grep -E '/dev_[0-9A-F_]+$'); do
        [ "$(busctl get-property org.bluez "$path" org.bluez.Device1 Paired 2>/dev/null)" = "b true" ] || continue
        name=$(busctl get-property org.bluez "$path" org.bluez.Device1 Name 2>/dev/null)
        case "$name" in
          "s \"$prefix"*)
            busctl set-property org.bluez "$path" org.bluez.Device1 Trusted b true \
              && echo "trusted $name at $path"
            ;;
        esac
      done
    }

    ${lib.concatStringsSep "\n" (lib.mapAttrsToList
      (label: mac: "trust ${lib.escapeShellArg mac} ${lib.escapeShellArg label}")
      trustedDevices)}
    ${lib.concatMapStringsSep "\n" (prefix: "trustByName ${lib.escapeShellArg prefix}") trustedNamePrefixes}
  '';
in
{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        FastConnectable = true;
        Experimental = true;   # enables battery reporting & LE features
      };
      Policy = {
        AutoEnable = true;
        ReconnectAttempts = 7;
        ReconnectIntervals = "1,2,4,8,16,32,64";
      };
    };
  };

  systemd.services.bluetooth-trust-devices = {
    description = "Mark known Bluetooth devices as trusted";
    after = [ "bluetooth.service" ];
    wants = [ "bluetooth.service" ];
    wantedBy = [ "bluetooth.target" ];
    path = [ pkgs.systemd pkgs.coreutils pkgs.gnugrep ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for _ in $(seq 30); do
        busctl tree org.bluez --list 2>/dev/null | grep -q '/dev_' && break
        sleep 1
      done
      ${trustDevices}
    '';
  };

  # Re-pairing wipes Trusted, so re-trust whenever a device's Paired flips.
  systemd.services.bluetooth-trust-on-pair = {
    description = "Trust known Bluetooth devices as soon as they pair";
    after = [ "bluetooth.service" ];
    partOf = [ "bluetooth.service" ];
    wantedBy = [ "bluetooth.target" ];
    path = [ pkgs.dbus ];
    serviceConfig = {
      Restart = "always";
      RestartSec = 5;
    };
    script = ''
      dbus-monitor --system \
        "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',arg0='org.bluez.Device1'" |
        while read -r line; do
          case "$line" in
            *'"Paired"'*) ${trustDevices} ;;
          esac
        done
    '';
  };

  environment.etc."wireplumber/wireplumber.conf.d/51-bluez.conf".text = ''
    monitor.bluez.properties = {
      bluez5.enable-sbc-xq = true
      bluez5.enable-msbc = true
      bluez5.enable-hw-volume = true
      bluez5.headset-roles = [ hsp_hs hsp_ag hfp_hg hfp_ag ]
      bluez5.auto-connect = [ hfp_hg a2dp_sink ]
    }

    monitor.bluez.rules = [
      {
        matches = [ { node.name = "~bluez_output.*" } ]
        actions = {
          update-props = {
            session.suspend-timeout-seconds = 0
          }
        }
      }
    ]
  '';
}
