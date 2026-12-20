{ config, lib, pkgs, inputs, keys, inventory, ... }:

{
  imports =
    [
      ./hardware-config.nix
      ./hardening.nix
      ./secureboot.nix
      ./single-signon.nix
      ./agent-vm.nix
      ./llama-server.nix
      ./audio.nix
      ../../modules/telemetry/metrics.nix
      inputs.lanzaboote.nixosModules.lanzaboote
    ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.trusted-users = [ "@wheel" ];
  nix.extraOptions = "!include ${config.age.secrets.nix-access-tokens.path}";

  nixpkgs.overlays = [
    (_: prev: {
      kdePackages = prev.kdePackages.overrideScope (_: kdePrev: {
        ksvg = kdePrev.ksvg.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [
            (prev.fetchpatch {
              url = "https://github.com/KDE/ksvg/commit/57527f7b998801264299d58a1cc68b6aa936f39b.patch";
              excludes = [ "autotests/itemtest.cpp" ];
              hash = "sha256-b76YQnquHgBfqfN6IJwU/VTOK5Af1XzeIzYp+aYMxGQ=";
            })
            (prev.fetchurl {
              url = "https://github.com/KDE/ksvg/commit/8cab6b343091c837dc542b3659d5cc37838ef9bf.patch";
              hash = "sha256-0ab4A+majEB7pRfcQHc/z7nZPKVD5Y8dm3kvEiAX3/k=";
            })
          ];
        });
      });
    })
  ];

  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [
    "discord"
    "steam"
    "steam-unwrapped"
    "steam-run"
    "spotify"
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.supportedFilesystems = [ "btrfs" ];

  boot.initrd = {
    systemd.users.root.shell = "/usr/bin/systemd-tty-ask-password-agent";
    availableKernelModules = [ "r8169" ];
    network = {
      enable = true;
      flushBeforeStage2 = true;
      ssh = {
        enable = true;
        port = 2222;
        authorizedKeys = keys.sshAdmins;
        hostKeys = [ "/etc/secrets/initrd/ssh_host_mldsa44_ed25519_key" ];
      };
    };
  };

  boot.initrd.systemd.network.networks."10-ethernet" = {
    matchConfig.Type = "ether";
    networkConfig.DHCP = "ipv4";
  };

  networking.hostName = "pc";
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  networking.networkmanager.enable = true;
  networking.firewall.allowedTCPPorts = [ inventory.hosts.pc.ports.syncthingTransfer ];
  networking.firewall.allowedUDPPorts = [
    5353
    inventory.hosts.pc.ports.syncthingDiscovery
    inventory.hosts.pc.ports.syncthingTransfer
  ];
  services.resolved.settings.Resolve.MulticastDNS = "yes";
  hardware.enableRedistributableFirmware = true;
  hardware.amdgpu.overdrive.enable = true;

  systemd.services.amdgpu-tuning = {
    enable = true;
    description = "Apply GPU power limit, undervolt and fan settings";
    wantedBy = [ "multi-user.target" ];
    wants = [ "systemd-udev-settle.service" ];
    after = [ "systemd-udev-settle.service" ];
    serviceConfig.Type = "oneshot";
    script = ''
      gpu=/sys/bus/pci/devices/0000:03:00.0
      if [[ $(< "$gpu/vendor") != 0x1002 ||
            $(< "$gpu/device") != 0x7550 ||
            $(< "$gpu/subsystem_vendor") != 0x1eae ||
            $(< "$gpu/subsystem_device") != 0x8811 ]]; then
        printf 'GPU identity mismatch at %s; refusing to apply tuning\n' "$gpu" >&2
        exit 1
      fi

      isPowerReady=false
      for attempt in {1..50}; do
        for power_cap in "$gpu"/hwmon/hwmon*/power1_cap; do
          if [[ -e "$power_cap" ]]; then
            isPowerReady=true
            break 2
          fi
        done
        sleep 0.1
      done
      if [[ "$isPowerReady" != true ]]; then
        printf 'GPU power controls not ready at %s\n' "$gpu" >&2
        exit 1
      fi

      printf '285000000\n' > "$gpu"/hwmon/hwmon*/power1_cap
      printf 'vo -60\n' > "$gpu/pp_od_clk_voltage"
      printf 'c\n' > "$gpu/pp_od_clk_voltage"
      printf '1200\n' > "$gpu/gpu_od/fan_ctrl/acoustic_limit_rpm_threshold"
      printf 'c\n' > "$gpu/gpu_od/fan_ctrl/acoustic_limit_rpm_threshold"
      printf '65\n' > "$gpu/gpu_od/fan_ctrl/fan_zero_rpm_stop_temperature"
      printf 'c\n' > "$gpu/gpu_od/fan_ctrl/fan_zero_rpm_stop_temperature"
      printf '900\n' > "$gpu/gpu_od/fan_ctrl/acoustic_target_rpm_threshold"
      printf 'c\n' > "$gpu/gpu_od/fan_ctrl/acoustic_target_rpm_threshold"
    '';
  };

  systemd.services.gpu-leds-off = {
    description = "Turn off GPU LEDs through the motherboard ARGB header";
    wantedBy = [ "multi-user.target" ];
    wants = [ "systemd-udev-settle.service" ];
    after = [ "systemd-udev-settle.service" ];
    serviceConfig.Type = "oneshot";
    script = ''
      ${pkgs.openrgb}/bin/openrgb --noautoconnect \
        --device 'X870M AORUS ELITE WIFI7 ICE' \
        --zone 1 --size 32 --mode Static --color 000000
    '';
  };

  services.udev.extraRules = ''
    KERNEL=="hidraw*", ATTRS{idVendor}=="19f5", MODE="0666"
    KERNEL=="hidraw*", ATTRS{idVendor}=="3434", ATTRS{idProduct}=="d09d", MODE="0666"
    KERNEL=="hidraw*", ATTRS{idVendor}=="3434", ATTRS{idProduct}=="d05a", MODE="0666"
  '';

  homelab.metrics = {
    enable = true;
    remoteWriteUrl = "https://metrics.internal.veetik.com/api/v1/write";
    username = "telemetry";
    passwordFile = config.age.secrets.telemetry-pass.path;
  };

  time.timeZone = "Europe/Helsinki";

  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "fi_FI.UTF-8";
    LC_IDENTIFICATION = "fi_FI.UTF-8";
    LC_MEASUREMENT = "fi_FI.UTF-8";
    LC_MONETARY = "fi_FI.UTF-8";
    LC_NAME = "fi_FI.UTF-8";
    LC_NUMERIC = "fi_FI.UTF-8";
    LC_PAPER = "fi_FI.UTF-8";
    LC_TELEPHONE = "fi_FI.UTF-8";
    LC_TIME = "fi_FI.UTF-8";
  };

  services.xserver.enable = true;
  services.xserver.videoDrivers = [ "amdgpu" ];
  services.xserver.deviceSection = ''
    Option "VariableRefresh" "true"
  '';
  services.desktopManager.plasma6.enable = true;
  hardware.i2c.enable = true;

  services.displayManager.sddm.enable = true;

  services.xserver.xkb = {
    layout = "fi";
    variant = "mac";
    options = "ctrl:nocaps";
  };

  services.libinput = {
    enable = true;
    mouse = {
      accelProfile = "flat";
      accelSpeed = "-0.3";
      naturalScrolling = true;
    };
  };

  console.keyMap = "fi";

  services.printing.enable = true;

  hardware.printers = {
    ensureDefaultPrinter = "HP_LaserJet_M110w";
    ensurePrinters = [{
      name = "HP_LaserJet_M110w";
      description = "HP LaserJet M110w";
      deviceUri = "ipp://${inventory.hosts.printer.ipv4}:${toString inventory.hosts.printer.ports.ipp}/printers/HP_LaserJet_M110w";
      model = "everywhere";
      ppdOptions.PageSize = "A4";
    }];
  };

  # services.xserver.libinput.enable = true;

  programs.zsh.enable = true;

  users.users."veeti" = {
    shell = pkgs.zsh;
    isNormalUser = true;
    description = "veeti";
    extraGroups = [ "networkmanager" "wheel" "video" "render" ];
    openssh.authorizedKeys.keys = keys.sshAdmins;
    hashedPasswordFile = config.age.secrets.password.path;
  };

  age.identityPaths = [ "/etc/age/host-pq.key" ];

  age.secrets.nix-access-tokens = {
    owner = "veeti";
    mode = "0400";
  };
  age.secrets.syncthing-cert.owner = "veeti";
  age.secrets.syncthing-key.owner = "veeti";
  age.secrets.syncthing-gui-password.owner = "veeti";
  home-manager.users.veeti.services.syncthing = {
    guiCredentials = {
      username = "veeti";
      passwordFile = config.age.secrets.syncthing-gui-password.path;
    };
    cert = config.age.secrets.syncthing-cert.path;
    key = config.age.secrets.syncthing-key.path;
  };

  programs.steam.enable = true;

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
  };

  environment.systemPackages = with pkgs; [
    vim
    neovim
    git
    sbctl
    ddcutil
    kdePackages.ksshaskpass
    kdePackages.sddm-kcm
    wl-clipboard
    jellyfin-mpv-shim
    (mpv-unwrapped.override { waylandSupport = true; })
    btop
  ];

  services.colord.enable = true;
  programs.dconf.enable = true;

  fonts = {
    enableDefaultPackages = true;
    packages = with pkgs; [
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
      liberation_ttf
      jetbrains-mono
      nerd-fonts.jetbrains-mono
      nerd-fonts.symbols-only
    ];
    fontconfig.defaultFonts = {
      monospace = [ "JetBrainsMono Nerd Font" ];
      sansSerif = [ "Noto Sans" ];
      serif = [ "Noto Serif" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      PubkeyAuthentication = true;
      ChallengeResponseAuthentication = false;
      X11Forwarding = false;
    };
    hostKeys = [{ type = "mldsa44-ed25519"; path = "/etc/ssh/ssh_host_mldsa44_ed25519_key"; }];
  };

  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # networking.firewall.enable = false;

  system.stateVersion = "26.05";

}
