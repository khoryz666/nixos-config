# The laptop itself: a ThinkPad with UEFI and one SSD, AMD or Intel. For a model's
# own quirks, swap lenovo-thinkpad below for its nixos-hardware profile, such as
# lenovo-thinkpad-e14-amd or lenovo-thinkpad-t14.
{ nixos-hardware, pkgs, username, ... }:
{
  imports = [
    nixos-hardware.nixosModules.lenovo-thinkpad # laptop power, TrackPoint
    nixos-hardware.nixosModules.common-pc-laptop-ssd # TRIM
    ./disk.nix
  ];
  # Lenovo's driver for the Elan reader in the ThinkPad E14 and E15 (04f3:0c4b).
  # The built-in one takes it for a swipe reader and loses the connection.
  services.fprintd.tod = { enable = true; driver = pkgs.libfprint-2-tod1-elan; };
  # Drivers needed before the disk is mounted: NVMe or SATA, btrfs, and USB for
  # keyboards and installer sticks. KVM loads itself for the CPU it finds.
  boot.initrd.availableKernelModules = [ "nvme" "ahci" "btrfs" "xhci_pci" "thunderbolt" "usb_storage" "sd_mod" ];
  # AMD only: Intel's is 17 MB more to read at every boot. On an Intel laptop,
  # change amd to intel.
  hardware.cpu.amd.updateMicrocode = true;

  # Closing the lid keeps everything running, screen off and locked (lid-close in
  # niri/config.kdl). On battery it still sleeps after half an hour idle, see
  # noctalia/config.toml.
  services.logind.settings.Login.HandleLidSwitch = "ignore";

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
        # Lets the user read (not change) the copies of their own files, so
        # Settings > Restore a file needs no password. See bin/restore.sh.
        ALLOW_USERS = [ username ];
        SYNC_ACL = true;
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
