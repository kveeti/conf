{ config, inventory, lib, pkgs, ... }:

{
  networking.firewall = {
    enable = true;
    allowPing = false;
    allowedTCPPorts = [ ];
    allowedUDPPorts = [ ];
    extraInputRules = ''
      ip saddr { ${inventory.networks.trusted.cidr4}, ${inventory.networks.wireguard.cidr4} } tcp dport 23000-23999 accept
      iifname "enp9s0" meta nfproto ipv6 tcp dport 23000-23999 accept
      ip saddr { ${inventory.networks.trusted.cidr4}, ${inventory.networks.wireguard.cidr4} } udp dport 23000-23999 accept
      iifname "enp9s0" meta nfproto ipv6 udp dport 23000-23999 accept
    '';
  };
  networking.nftables.enable = true;

  boot.kernel.sysctl = {
    "kernel.kptr_restrict" = 2;
    "kernel.dmesg_restrict" = 1;
    "kernel.printk" = "3 3 3 3";
    "kernel.yama.ptrace_scope" = 1;
    "kernel.kexec_load_disabled" = 1;
    "kernel.unprivileged_bpf_disabled" = 1;
    "net.core.bpf_jit_harden" = 2;
    "kernel.perf_event_paranoid" = 3;
    "kernel.sysrq" = 0;
    "kernel.randomize_va_space" = 2;

    "net.ipv4.conf.all.rp_filter" = 1;
    "net.ipv4.conf.default.rp_filter" = 1;
    "net.ipv4.conf.all.accept_redirects" = 0;
    "net.ipv4.conf.default.accept_redirects" = 0;
    "net.ipv4.conf.all.secure_redirects" = 0;
    "net.ipv4.conf.default.secure_redirects" = 0;
    "net.ipv6.conf.all.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;
    "net.ipv4.conf.all.send_redirects" = 0;
    "net.ipv4.conf.default.send_redirects" = 0;
    "net.ipv4.conf.all.accept_source_route" = 0;
    "net.ipv4.conf.default.accept_source_route" = 0;
    "net.ipv6.conf.all.accept_source_route" = 0;
    "net.ipv6.conf.default.accept_source_route" = 0;
    "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
    "net.ipv4.icmp_ignore_bogus_error_responses" = 1;
    "net.ipv4.tcp_syncookies" = 1;
    "net.ipv4.conf.all.log_martians" = 1;
    "net.ipv4.conf.default.log_martians" = 1;
  };

  security.protectKernelImage = true;
  security.forcePageTableIsolation = true;

  boot.blacklistedKernelModules = [
    "dccp"
    "sctp"
    "rds"
    "tipc"
  ];

  security.apparmor = {
    enable = true;
    packages = [ pkgs.apparmor-profiles ];
  };

  security.audit.enable = true;
  security.auditd.enable = true;

  security.sudo = {
    execWheelOnly = true;
    wheelNeedsPassword = false;
    extraConfig = ''
      Defaults lecture = never
    '';
  };
  users.users.root.hashedPassword = "!";
  users.mutableUsers = true;

  services.fwupd.enable = true;

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  nix.optimise.automatic = true;
  nix.settings.auto-optimise-store = true;

  # ---- Optional, breakage-prone. Uncomment to go fully strict: ----
  # environment.memoryAllocator.provider = "graphene-hardened-light";
  # security.lockKernelModules = true;   # blocks loading modules after boot
}
