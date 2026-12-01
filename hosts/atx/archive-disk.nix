{
  boot.initrd = {
    availableKernelModules = [ "usb_storage" ];
    luks.devices.cryptarchive = {
      device = "/dev/disk/by-id/usb-WD_Elements_2621_575837324442345238464636-0:0";
      allowDiscards = true;
      crypttabExtraOpts = [
        "nofail"
        "x-systemd.device-timeout=15s"
        "timeout=0"
        "tries=3"
      ];
    };
  };

  fileSystems."/mnt/archive" = {
    device = "/dev/mapper/cryptarchive";
    fsType = "btrfs";
    options = [
      "nofail"
      "x-systemd.device-timeout=15s"
    ];
  };

  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = [ "/mnt/archive" ];
  };
}
