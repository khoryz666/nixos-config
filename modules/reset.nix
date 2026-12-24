# Factory reset without a USB stick: `factory-reset`, or Settings > Factory reset.
# bin/factory-reset.sh asks, bin/factory-reset-boot.sh erases at the next start.
# INTENT: it relies on the layout in hosts/*/disk.nix, where /nix is a subvolume
# of its own. A subvolume added there that holds personal data belongs in
# `volumes` in the boot script too.
{ ... }:
{
  boot.initrd.systemd.services.factory-reset = {
    description = "Erase personal data if a factory reset was asked for";
    wantedBy = [ "initrd.target" ];
    requires = [ "dev-mapper-cryptroot.device" ];
    after = [ "dev-mapper-cryptroot.device" ];
    before = [ "sysroot.mount" "initrd-root-fs.target" ];
    unitConfig.DefaultDependencies = false;
    serviceConfig.Type = "oneshot";
    script = builtins.readFile ../bin/factory-reset-boot.sh;
  };

  # Mount /home before accounts are made. INTENT: NixOS makes accounts and their
  # home folders in the initrd. With /home mounted later, a new home folder was
  # made underneath it and hidden, so the login after a reset had none and failed.
  fileSystems."/home".neededForBoot = true;

  # Says that the running system can do it. The command looks for this file.
  environment.etc."factory-reset".text = "This system can erase itself at the next start.\n";
}
