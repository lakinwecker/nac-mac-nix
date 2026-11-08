{ ... }:
{
  services.nginx = {
    enable = true;
    virtualHosts.nix-cache = {
      listen = [ { addr = "0.0.0.0"; port = 8080; } ];
      root = "/mnt/backup/nix-cache";
    };
  };

  networking.firewall.interfaces.enp5s0.allowedTCPPorts = [ 8080 ];
  networking.firewall.interfaces.nebula1.allowedTCPPorts = [ 8080 ];
}
