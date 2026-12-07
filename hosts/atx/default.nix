{ config, adminKeys, inventory, ... }:

let
  ports = config.homelab.ports;
in {
  imports = [
    ../../modules/profiles/base.nix
    ../../modules/profiles/server.nix
    ../../modules/features/disk-health.nix
    ../../modules/features/port-registry.nix
    ../../modules/services/microvms.nix
    ../../modules/telemetry/logs.nix
    ../../modules/telemetry/metrics.nix
    ./archive-disk.nix
    ./certificates.nix
    ./backup-vm.nix
    ./disk.nix
    ./hardware.nix
    ./media-certificate.nix
    ./media/default.nix
    ./minecraft/default.nix
    ./network.nix
    ./printer-vm.nix
    ./storage.nix
  ];

  age.identityPaths = [ "/etc/age/host-pq.key" ];

  age.secrets = {
    password = {};
    telemetry-pass = {};
  };

  homelab.admin = {
    authorizedKeys = adminKeys;
    passwordFile = config.age.secrets.password.path;
  };

  boot = {
    supportedFilesystems = [ "zfs" ];
    zfs.forceImportRoot = false;
    kernelParams = [
      "ip=dhcp"
      "intel_iommu=on"
      "iommu=pt"
    ];
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };

    initrd = {
      availableKernelModules = [ "igc" ];
      kernelModules = [ "vfio_pci" "vfio" "vfio_iommu_type1" ];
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
    hostId = "7161ba6b";
    useDHCP = false;
    useNetworkd = true;
    firewall.allowedTCPPorts = [ ports.ssh ];
  };

  services = {
    openssh.ports = [ ports.ssh ];
    prometheus.exporters.smartctl.port = ports.smartctlExporter;
  };

  homelab = {
    metrics = {
      enable = true;
      listenAddress = "127.0.0.1:${toString ports.vmagent}";
      nodeExporter = {
        port = ports.nodeExporter;
        collectors = [ "systemd" "zfs" ];
      };
      remoteWriteUrl = "https://metrics.internal.veetik.com/api/v1/write";
      username = "telemetry";
      passwordFile = config.age.secrets.telemetry-pass.path;
    };

    logs = {
      enable = true;
      url = "https://logs.internal.veetik.com";
      username = "telemetry";
      passwordFile = config.age.secrets.telemetry-pass.path;
    };
  };

  users.groups.cert-readers.gid = 6500;
  systemd.tmpfiles.rules = [ "d /var/lib/microvms 0755 root root -" ];

  boot.kernel.sysctl = {
    "kernel.panic" = 30;
    "net.ipv4.ip_forward" = 0;
    "net.ipv4.conf.all.forwarding" = 0;
    "net.ipv6.conf.all.forwarding" = 0;
  };

  zramSwap = {
    enable = true;
    memoryPercent = 25;
  };

  system.stateVersion = "25.11";
}
