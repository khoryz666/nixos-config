# Lenovo ThinkPad E14 Gen 3: AMD Ryzen 7 5700U, Radeon graphics, NVMe, UEFI.
{ nixos-hardware, ... }:
{
  imports = [
    nixos-hardware.nixosModules.lenovo-thinkpad-e14-amd # CPU, GPU, SSD and laptop tweaks for this model
    ./disk.nix
  ];
  # Drivers needed before the disk is mounted: NVMe, btrfs, and USB for keyboards and installer sticks.
  boot.initrd.availableKernelModules = [ "nvme" "btrfs" "xhci_pci" "usb_storage" "sd_mod" ];
  boot.kernelModules = [ "kvm-amd" ];
  hardware.cpu.amd.updateMicrocode = true;

  # Timeshift-style snapshots: hourly/daily/weekly/monthly timelines for the
  # system and home, with old ones cleaned up. The .snapshots subvolumes come
  # from disk.nix. Run `sudo snapper -c root list` to see them.
  services.snapper = {
    persistentTimer = true;
    configs = {
      root = {
        SUBVOLUME = "/";
        TIMELINE_CREATE = true;
        TIMELINE_CLEANUP = true;
        TIMELINE_LIMIT_HOURLY = 5;
        TIMELINE_LIMIT_DAILY = 7;
        TIMELINE_LIMIT_WEEKLY = 4;
        TIMELINE_LIMIT_MONTHLY = 6;
        TIMELINE_LIMIT_YEARLY = 0;
      };
      home = {
        SUBVOLUME = "/home";
        TIMELINE_CREATE = true;
        TIMELINE_CLEANUP = true;
        TIMELINE_LIMIT_HOURLY = 5;
        TIMELINE_LIMIT_DAILY = 7;
        TIMELINE_LIMIT_WEEKLY = 4;
        TIMELINE_LIMIT_MONTHLY = 6;
        TIMELINE_LIMIT_YEARLY = 0;
      };
    };
  };
  # Check the SSD for btrfs checksum errors monthly.
  services.btrfs.autoScrub.enable = true;
}
