{ ... }:
{
  nix.settings.substituters = [
    "http://192.168.50.15:8080"
    "http://172.16.100.7:8080"
  ];
  nix.settings.trusted-public-keys = [ "trunkie-cache-1:ATwJug7l7ncXepgFGT6nJSyGCgQuP98FP7bpx4816gs=" ];
  nix.settings.connect-timeout = 5;
}
