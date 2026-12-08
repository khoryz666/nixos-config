{ modulesPath, ... }:
{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix") # virtio drivers, replaces hardware-configuration.nix
    ./disk.nix
  ];
  networking.hostName = "nixos-vm";
  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true; # clipboard sharing with virt-manager

  # Host folder shared through virtiofs (target dir "nixcfg").
  # nofail: boot still works when the share is not attached.
  fileSystems."/mnt/nixcfg" = { device = "nixcfg"; fsType = "virtiofs"; options = [ "nofail" ]; };

  # Only for `nixos-rebuild build-vm` / vmWithDisko test runs, never the installed system.
  virtualisation.vmVariant = {
    users.users.hongye.initialPassword = "test";
    virtualisation = { memorySize = 4096; cores = 4; };
  };
  virtualisation.vmVariantWithDisko = {
    users.users.hongye.initialPassword = "test";
    virtualisation = { memorySize = 4096; cores = 4; };
  };
}
