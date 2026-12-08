# Lenovo ThinkPad E14 Gen 3: AMD Ryzen 7 5700U, Radeon graphics, NVMe, UEFI.
{ nixos-hardware, ... }:
{
  imports = [
    nixos-hardware.nixosModules.lenovo-thinkpad-e14-amd # CPU, GPU, SSD and laptop tweaks for this model
    ./disk.nix
  ];
  # Drivers needed before the disk is mounted: NVMe, and USB for keyboards and installer sticks.
  boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "usb_storage" "sd_mod" ];
  boot.kernelModules = [ "kvm-amd" ];
  hardware.cpu.amd.updateMicrocode = true;
}
