{ config, pt, mkNginxPublic, ... }:

let
  ports = config.homelab.ports;
in {
  imports = [ pt.nixosModules.default ];

  services.publictransit = {
    enable = true;
    port = ports.pt;
    webtransportPort = ports.ptWebtransport;
    environmentFile = config.age.secrets.pt-env.path;
  };

  services.nginx.virtualHosts."pt.veetik.com" = mkNginxPublic {
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString ports.pt}";
      extraConfig = ''
        proxy_buffering off;
        proxy_set_header If-Modified-Since "";
        proxy_hide_header Last-Modified;
      '';
    };
  };
}
