{ config, shareKeys, mkNginxPublic, ... }:

{
  users.groups.share = {};
  users.users.share = {
    isSystemUser = true;
    group = "share";
    hashedPassword = "*";
    openssh.authorizedKeys.keys = map (key: "restrict,port-forwarding ${key}") shareKeys;
  };

  systemd.tmpfiles.rules = [
    "d /run/share 2710 share ${config.services.nginx.group} 1d"
  ];

  services.openssh = {
    settings.AllowUsers = [ "share" ];
    extraConfig = ''
      Match User share
        AllowTcpForwarding remote
        PermitListen none
        AllowStreamLocalForwarding remote
        StreamLocalBindUnlink yes
        StreamLocalBindMask 0117
        GatewayPorts no
        PermitTTY no
        X11Forwarding no
        AllowAgentForwarding no
        PermitUserRC no
        ForceCommand /run/current-system/sw/bin/nologin
    '';
  };

  services.nginx = {
    appendHttpConfig = ''
      limit_req_zone $binary_remote_addr zone=share_req:10m rate=20r/s;
      limit_conn_zone $binary_remote_addr zone=share_conn:10m;
    '';

    virtualHosts."share.veetik.com" = mkNginxPublic {
      useACMEHost = "share.veetik.com";
      serverName = ''"~^(?<token>[a-z2-7]{26})\.share\.veetik\.com$"'';
      extraConfig = ''
        client_max_body_size 50m;
        limit_req zone=share_req burst=40 nodelay;
        limit_conn share_conn 20;

        add_header Referrer-Policy "no-referrer" always;
        add_header X-Robots-Tag "noindex, nofollow" always;
      '';
      locations."/" = {
        proxyPass = "http://unix:/run/share/$token.sock";
        proxyWebsockets = true;
        extraConfig = ''
          proxy_buffering off;
          proxy_read_timeout 30m;
        '';
      };
    };
  };
}
