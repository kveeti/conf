{ config, mov, mkNginxPublic, ... }:

let
  ports = config.homelab.ports;
in {
  imports = [ mov.nixosModules.default ../../modules/services/postgresql.nix ];

  services.mov = {
    enable = true;
    environment = {
      HOST = "127.0.0.1";
      PORT = toString ports.mov;
      DB_URL = "postgresql://mov@localhost/mov?host=/run/postgresql";
    };
  };

  homelab.postgresql.databases.mov = { };

  services.nginx.virtualHosts."mov.veetik.com" = mkNginxPublic {
    locations."/".proxyPass = "http://127.0.0.1:${toString ports.mov}";
  };
}
