{ config, adminKeys, pkgs, ... }:

let
  ports = config.homelab.ports;
in {
  imports = [
    ../../modules/profiles/base.nix
    ../../modules/profiles/server.nix
    ../../modules/features/port-registry.nix
    ../../modules/features/disk-health.nix
    ../../modules/services/microvms.nix
    ./certificates.nix
    ./ddns.nix
    ./disk.nix
    ./dns.nix
    ./firewall.nix
    ./hardware.nix
    ./hardening.nix
    ./home-assistant/default.nix
    ./network.nix
    ./secure-boot.nix
    ./sqm.nix
    ./suricata.nix
    ./telemetry.nix
    ./unifi.nix
    ./wireguard.nix
  ];

  age.identityPaths = [ "/etc/age/host-pq.key" ];

  age.secrets.password = {};
  users.groups.cert-readers.gid = 6500;

  homelab.admin = {
    authorizedKeys = adminKeys;
    passwordFile = config.age.secrets.password.path;
  };

  services = {
    openssh.ports = [ ports.ssh ];
    prometheus.exporters.smartctl.port = ports.smartctlExporter;
  };

  networking = {
    useDHCP = false;
    useNetworkd = true;
  };

  environment.systemPackages = with pkgs; [
    bridge-utils
    ethtool
    iproute2
    speedtest-cli
    tcpdump
    wireguard-tools
  ];

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  system.stateVersion = "25.05";
}
