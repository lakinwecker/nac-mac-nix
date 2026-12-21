# slk — Slack TUI (https://getslk.sh), from the `slk` flake input.
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.slk ];
}
