# The laptop itself: a ThinkPad with UEFI and one SSD, AMD or Intel. For a model's
# own quirks, swap lenovo-thinkpad below for its nixos-hardware profile, such as
# lenovo-thinkpad-e14-amd or lenovo-thinkpad-t14.
{ config, nixos-hardware, pkgs, username, ... }:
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

  # Closing the lid on the charger, or with a second screen, keeps everything
  # running, screen off and locked (lid-close in niri/config.kdl). On battery it sleeps.
  # INTENT: a closed laptop off the charger is on its way into a bag, and must never
  # stay awake there. The idle sleep in noctalia/config.toml is not enough for that:
  # it looks at the battery once, half an hour after the last key.
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "ignore";
    HandleLidSwitchDocked = "ignore";
  };
  # logind acts when the lid moves, not when the charger is pulled from a laptop
  # that is closed already. So that is looked at here, with logind's own answers.
  # DEBUG: close the lid on the charger, unplug, wait ten seconds, open it, then
  # `journalctl -u unplugged-while-closed`.
  services.udev.extraRules = ''
    ACTION=="change", SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ATTR{online}=="0", RUN+="${config.systemd.package}/bin/systemctl --no-block start unplugged-while-closed.service"
  '';
  systemd.services.unplugged-while-closed = {
    description = "Sleep if the charger was pulled while the lid is closed";
    path = [ config.systemd.package ];
    serviceConfig.Type = "oneshot";
    script = ''
      is() {
        [ "$(busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager "$1")" = "b true" ]
      }
      # logind's Docked is about docks only, so screens are looked up here.
      screen() { grep -lx connected /sys/class/drm/card*-*/status 2> /dev/null | grep -qvE 'eDP|LVDS|DSI'; }
      sleep 5 # a loose plug is not a trip
      if is LidClosed && ! is Docked && ! screen && ! is OnExternalPower; then
        echo "Closed and off the charger, so it sleeps."
        systemctl suspend
      fi
    '';
  };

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
