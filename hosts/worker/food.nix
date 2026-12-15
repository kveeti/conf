{ config, food, mkNginxPublic, ... }:

let
  ports = config.homelab.ports;
in {
  imports = [ food.nixosModules.default ../../modules/services/postgresql.nix ];

  services.food = {
    enable = true;
    port = ports.food;
    environmentFile = config.age.secrets.food-env.path;
    environment = {
      APP_URL = "https://food.veetik.com";
      DATABASE_URL = "postgresql://food@localhost/food?host=/run/postgresql";
      OIDC_ISSUER = "https://auth.veetik.com/realms/main";
      OIDC_CLIENT_ID = "food";
      OTEL_EXPORTER_OTLP_ENDPOINT = "http://127.0.0.1:${toString ports.otelGrpc}";
    };

    nginx = {
      enable = true;
      virtualHost = "food.veetik.com";
    };

    catalog.off = {
      enable = true;
      countries = [ "en:finland" "en:germany" ];
      deltaSync.url = "https://static.openfoodfacts.org/data/delta/index.txt";
      fullSync.url = "https://static.openfoodfacts.org/data/openfoodfacts-products.jsonl.gz";
    };
  };

  homelab.postgresql.databases.food.backup = {
    passwordFile = config.age.secrets.restic-food-password.path;
  };

  services.nginx.virtualHosts."food.veetik.com" = mkNginxPublic {
    locations."= /api/health" = {
      proxyPass = "http://127.0.0.1:${toString ports.food}/health";
      extraConfig = "access_log off;";
    };
  };
}
