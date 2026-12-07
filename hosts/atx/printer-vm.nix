{ adminKeys, inventory, lib, ... }:

let
  name = "printer";
  stateRoot = "/var/lib/microvms/${name}";
  host = inventory.hosts.${name};
  network = inventory.networks.${host.network};
  mac = "02:00:00:28:00:0e";
in {
  boot.blacklistedKernelModules = [ "usblp" ];

  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTR{idVendor}=="03f0", ATTR{idProduct}=="0272", GROUP="kvm"
  '';

  system.activationScripts.printer-files.text = ''
    install -d -m 0755 ${stateRoot}/ssh
  '';

  systemd.network.networks."60-vm-printer" = {
    matchConfig.Name = "vm-printer";
    networkConfig.Bridge = "br-${network.interface}";
  };

  microvm.vms.printer = {
    specialArgs = { inherit adminKeys inventory; };
    config = { config, pkgs, ... }: {
      imports = [
        ../../modules/profiles/base.nix
        ../../modules/profiles/server.nix
        ../../modules/features/port-registry.nix
        ../../modules/services/microvm-volumes.nix
      ];

      homelab = {
        admin.authorizedKeys = adminKeys;
        volumeSize = 64;
        volumes.cups = {
          owner = "root";
          mode = "0755";
        };
      };

      networking = {
        hostName = host.hostname;
        useDHCP = false;
        useNetworkd = true;
        firewall.allowedTCPPorts = [ config.homelab.ports.ssh ];
      };

      services.openssh = {
        ports = [ config.homelab.ports.ssh ];
        hostKeys = lib.mkForce [{
          path = "/run/ssh-host/ssh_host_mldsa44_ed25519_key";
          type = "mldsa44-ed25519";
        }];
      };
      systemd.services.sshd-keygen.unitConfig.RequiresMountsFor = "/run/ssh-host";

      microvm = {
        hypervisor = "qemu";
        mem = 256;
        vcpu = 1;
        interfaces = [{
          type = "tap";
          id = "vm-printer";
          inherit mac;
        }];
        devices = [{
          bus = "usb";
          path = "vendorid=0x03f0,productid=0x0272";
        }];
        shares = [
          {
            source = "/nix/store";
            mountPoint = "/nix/.ro-store";
            tag = "ro-store";
            proto = "virtiofs";
          }
          {
            source = "${stateRoot}/ssh";
            mountPoint = "/run/ssh-host";
            tag = "ssh-host";
            proto = "virtiofs";
          }
        ];
      };

      boot.loader = {
        grub.enable = false;
        systemd-boot.enable = false;
      };

      systemd.network = {
        enable = true;
        networks."10-ethernet" = {
          matchConfig.MACAddress = mac;
          address = [ "${host.ipv4}/${lib.last (lib.splitString "/" network.cidr4)}" ];
          routes = [{ Gateway = network.router4; }];
          networkConfig = {
            DHCP = "no";
            DNS = [ network.router4 ];
          };
        };
      };

      services.printing = {
        enable = true;
        drivers = [ pkgs.hplip ];
        listenAddresses = [ "*:${toString config.homelab.ports.ipp}" ];
        allowFrom = [ "all" ];
        browsing = true;
        defaultShared = true;
        openFirewall = true;
      };

      hardware.printers = {
        ensureDefaultPrinter = "HP_LaserJet_M110w";
        ensurePrinters = [{
          name = "HP_LaserJet_M110w";
          description = "HP LaserJet M110w";
          deviceUri = "hp:/usb/HP_LaserJet_M109-M112?serial=VNC3M17074";
          model = "drv:///hp/hpcups.drv/hp-laserjet_m109-m112.ppd";
        }];
      };

      systemd.services.cups-browsed.enable = false;

      services.avahi = {
        enable = true;
        nssmdns4 = true;
        openFirewall = true;
        publish = {
          enable = true;
          userServices = true;
        };
      };

      system.stateVersion = "25.11";
    };
  };
}
