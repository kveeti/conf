{ config, lib, adminKeys, inventory, ... }:

let
  host = inventory.hosts.worker;
  network = inventory.networks.${host.network};
  ports = config.homelab.ports;
in {
  imports = [
    ../../modules/profiles/base.nix
    ../../modules/profiles/server.nix
    ../../modules/features/port-registry.nix
    ../../modules/features/secure-boot.nix
    ./bookmarks.nix
    ./disk.nix
    ./food.nix
    ./hardware.nix
    ./keycloak.nix
    ./mail.nix
    ./mediamtx.nix
    ./monitoring
    ./money.nix
    ./modi.nix
    ./mov.nix
    ./papra.nix
    ./pt.nix
    ./radicale.nix
    ./tls.nix
    ./rss.nix
    ./share.nix
    ./shared-folder.nix
    ./tasks.nix
    ./weather.nix
  ];

  age.identityPaths = [ "/etc/age/host-pq.key" ];

  homelab.admin = {
    authorizedKeys = adminKeys;
    passwordFile = config.age.secrets.password.path;
  };

  boot = {
    lanzaboote.autoEnrollKeys.enable = lib.mkForce false;
    supportedFilesystems = [ "zfs" ];
    zfs.forceImportRoot = false;
    kernelParams = [ "ip=dhcp" ];

    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };

    initrd = {
      availableKernelModules = [ "igb" "ixgbe" "e1000e" ];
      systemd.users.root.shell = "/usr/bin/systemd-tty-ask-password-agent";
      network = {
        enable = true;
        ssh = {
          enable = true;
          port = ports.initrdSsh;
          authorizedKeys = adminKeys;
          hostKeys = [ "/etc/secrets/initrd/ssh_host_mldsa44_ed25519_key" ];
        };
      };
    };
  };

  networking = {
    hostId = "ba61c0d5";
    useDHCP = false;
    useNetworkd = true;
    nftables.enable = true;
    firewall.allowedTCPPorts = [ ports.ssh ];
  };

  systemd.network = {
    enable = true;
    networks = {
      "10-lan" = {
        matchConfig.Name = "en*";
        address = [ "${host.ipv4}/24" ];
        routes = [{ Gateway = network.router4; }];
        networkConfig = {
          DHCP = "no";
          DNS = [ network.router4 ];
        };
      };
    };
  };

  services = {
    openssh.ports = [ ports.ssh ];
    prometheus.exporters.smartctl.port = ports.smartctlExporter;
    zfs = {
      autoScrub.enable = true;
      trim.enable = true;
    };
  };

  system.stateVersion = "25.11";
}
