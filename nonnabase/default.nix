# Nonnabase, chess database and analysis, from the `nonnabase` flake input.
{ pkgs, ... }:
{
  # Nonnabase registers engines by path: add /run/current-system/sw/bin/stockfish, which outlives GC.
  environment.systemPackages = [ pkgs.nonnabase pkgs.stockfish ];
}
