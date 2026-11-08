{ ... }:
{
  imports = [ ./client.nix ];

  nix.settings.substituters = [ "http://172.16.100.7:8080" ];
}
