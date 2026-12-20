{ config, lib, pkgs, pkgs-unstable, ... }:

let
  inventory = import ../../inventory.nix;
in
{
  imports = [
    ../../modules/home/common.nix
    ../../modules/home/desktop.nix
    ../../modules/home/nvim.nix
  ];

  home.username = "veeti";
  home.homeDirectory = "/home/veeti";
  home.stateVersion = "25.11";

  qt.kde.settings.powerdevilrc.AC.SuspendSession.idleTime = 0;

  services.syncthing.settings = {
    devices.mba.id = "7LBSUHY-4L47ERW-JUGZNRB-LQUF73W-72YL3F6-GDOEGPR-BMXTXC4-NYGTZQ6";
    folders.Synced.devices = [ "mba" ];
  };

  programs.bash.enable = true;

  programs.tmux = {
    plugins = [
      {
        plugin = pkgs.tmuxPlugins.resurrect;
        extraConfig = ''
          set -g @resurrect-capture-pane-contents 'on'
        '';
      }
    ];
    extraConfig = lib.mkAfter ''
      set -g @continuum-save-interval '15'
      set -g @continuum-restore 'on'
      run-shell ${pkgs.tmuxPlugins.continuum.rtp}
    '';
  };

  programs.firefox = {
    configPath = "${config.xdg.configHome}/mozilla/firefox";
    profiles.default.path = "klkbM7VY.Profile 1";
  };

  home.packages = with pkgs; [
    chromium
    kicad
    nvtopPackages.amd
    obs-studio
    prismlauncher
  ];

  xdg.dataFile."icons/breeze_cursors".source = "${pkgs.kdePackages.breeze}/share/icons/breeze_cursors";

  xdg.dataFile."applications/discord.desktop".text = builtins.replaceStrings
    [ "Exec=Discord" ]
    [ "Exec=Discord --ozone-platform=wayland --force-device-scale-factor=1" ]
    (builtins.readFile "${pkgs.discord}/share/applications/discord.desktop");

  services.easyeffects.enable = true;

  xdg.configFile."mimeapps.list".force = true;

  xdg.configFile."autostart/ssh-add.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=SSH keys
    Exec=${pkgs.coreutils}/bin/env SSH_ASKPASS=${pkgs.kdePackages.ksshaskpass}/bin/ksshaskpass SSH_ASKPASS_REQUIRE=force ${pkgs.openssh}/bin/ssh-add
    Terminal=false
  '';

  home.file.".ssh/config".text = ''
    AddKeysToAgent yes

    Host router
      HostName ${inventory.hosts.router.ipv4}

    Host atx
      HostName ${inventory.hosts.atx.ipv4}

    Host worker
      HostName ${inventory.hosts.worker.ipv4}

    Host worker-share
      HostName ${inventory.hosts.worker.ipv4}
      User share
      IdentityFile ~/.ssh/id_share
      IdentitiesOnly yes

    Host o11y
      HostName ${inventory.hosts.o11y.ipv4}
  '';

  programs.zsh.initContent = ''
    share() {
      local port="$1"
      local duration="''${2:-2h}"
      if [[ ! "$port" =~ ^[0-9]+$ ]] || (( port < 1 || port > 65535 )); then
        echo "usage: share <port> [duration]" >&2
        return 1
      fi

      local token
      token=$(head -c 16 /dev/urandom | base32 | tr 'A-Z' 'a-z' | tr -d '=')
      local sock="/run/share/$token.sock"

      echo "https://$token.share.veetik.com (expires in $duration)"
      timeout --foreground "$duration" ssh -N \
        -o ExitOnForwardFailure=yes \
        -o ServerAliveInterval=30 \
        -o ServerAliveCountMax=3 \
        -R "$sock:127.0.0.1:$port" \
        worker-share
    }
  '';

  home.file.".config/jellyfin-mpv-shim/mpv.conf".text = ''
    hwdec=auto-safe
    vo=gpu-next
    target-colorspace-hint=yes
  '';

}
