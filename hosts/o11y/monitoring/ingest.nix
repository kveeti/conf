{ config, pkgs, mkNginxInternal, ... }:

let
  htpasswdFile = "/var/lib/nginx/telemetry.htpasswd";
  ports = config.homelab.ports;

  pushTo = proxyPass: {
    inherit proxyPass;
    basicAuthFile = htpasswdFile;
    extraConfig = ''
      limit_except POST { deny all; }
      client_max_body_size 16m;
      proxy_request_buffering off;
      proxy_set_header Authorization "";
    '';
  };
in {
  imports = [ ../tls.nix ];

  system.activationScripts.telemetry-htpasswd = {
    deps = [ "agenix" "users" ];
    text = ''
      install -d -m 0750 -o nginx -g nginx /var/lib/nginx
      tmp=$(mktemp /var/lib/nginx/telemetry.htpasswd.XXXXXX)
      chmod 0600 "$tmp"
      printf '%s' "$(cat ${config.age.secrets.telemetry-pass.path})" \
        | ${pkgs.apacheHttpd}/bin/htpasswd -iB "$tmp" telemetry
      chown nginx:nginx "$tmp"
      mv -f "$tmp" ${htpasswdFile}
    '';
  };

  services.nginx.virtualHosts = {
    "o11y-metrics" = mkNginxInternal {
      serverName = "metrics.internal.veetik.com";
      locations = {
        "= /api/v1/write" = pushTo "http://127.0.0.1:${toString ports.victoriametrics}";
        "= /v1/metrics" = pushTo "http://127.0.0.1:${toString ports.victoriametrics}/opentelemetry/v1/metrics";
        "/".return = "404";
      };
    };

    "o11y-sensors-metrics" = mkNginxInternal {
      serverName = "sensors-metrics.internal.veetik.com";
      locations = {
        "= /api/v1/write" = pushTo "http://127.0.0.1:${toString ports.victoriametricsSensors}";
        "/".return = "404";
      };
    };

    "o11y-traces" = mkNginxInternal {
      serverName = "traces.internal.veetik.com";
      locations = {
        "= /v1/traces" = pushTo "http://127.0.0.1:${toString ports.otelCollector}";
        "/".return = "404";
      };
    };

    "o11y-logs" = mkNginxInternal {
      serverName = "logs.internal.veetik.com";
      locations = {
        "= /insert/elasticsearch/_bulk" = pushTo "http://127.0.0.1:${toString ports.victorialogs}";
        "/".return = "404";
      };
    };
  };

  networking.firewall.allowedTCPPorts = [ ports.https ];
}
