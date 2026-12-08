{ modulesPath, ... }:
{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ./hardware-configuration.nix
  ];
  networking.hostName = "nixos-vm";
  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true; # clipboard sharing with virt-manager

  # Host folder shared through virtiofs (target dir "nixcfg").
  fileSystems."/mnt/nixcfg" = { device = "nixcfg"; fsType = "virtiofs"; };
}
