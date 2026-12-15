{ config, pkgs, ... }:

let
  ports = config.homelab.ports;
in {
  services.opentelemetry-collector = {
    enable = true;
    package = pkgs.opentelemetry-collector-contrib;
    validateConfigFile = true;
    settings = {
      receivers.otlp.protocols = {
        grpc.endpoint = "127.0.0.1:${toString ports.otelGrpc}";
        http.endpoint = "127.0.0.1:${toString ports.otelHttp}";
      };

      processors = {
        resourcedetection = {
          detectors = [ "system" ];
          system.hostname_sources = [ "os" ];
        };

        batch = {};
      };

      extensions."basicauth/o11y".client_auth = {
        username = "telemetry";
        password_file = "/run/credentials/opentelemetry-collector.service/telemetry-pass";
      };

      exporters.otlp_http = {
        traces_endpoint = "https://traces.internal.veetik.com/v1/traces";
        metrics_endpoint = "https://metrics.internal.veetik.com/v1/metrics";
        auth.authenticator = "basicauth/o11y";
      };

      service = {
        extensions = [ "basicauth/o11y" ];
        pipelines = {
          traces = {
            receivers = [ "otlp" ];
            processors = [ "resourcedetection" "batch" ];
            exporters = [ "otlp_http" ];
          };
          metrics = {
            receivers = [ "otlp" ];
            processors = [ "resourcedetection" "batch" ];
            exporters = [ "otlp_http" ];
          };
        };
        telemetry.metrics = {
          level = "basic";
          readers = [{
            pull.exporter.prometheus = {
              host = "127.0.0.1";
              port = ports.otelCollectorMetrics;
            };
          }];
        };
      };
    };
  };

  homelab.metrics.scrapes.opentelemetry.targets = [ "127.0.0.1:${toString ports.otelCollectorMetrics}" ];

  systemd.services.opentelemetry-collector.serviceConfig.LoadCredential = [
    "telemetry-pass:${config.age.secrets.telemetry-pass.path}"
  ];
}
