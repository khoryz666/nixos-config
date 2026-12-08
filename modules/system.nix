# Shared by every host.
{ pkgs, ... }:
{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nixpkgs.config.allowUnfree = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.networkmanager.enable = true;
  time.timeZone = "Asia/Kuala_Lumpur";

  users.users.hongye = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" ];
    shell = pkgs.nushell;
  };

  programs.niri.enable = true;
  services.displayManager.gdm.enable = true;
  services.pipewire = { enable = true; pulse.enable = true; };
  services.gvfs.enable = true; # trash, MTP and network places in Nautilus

  environment.systemPackages = with pkgs; [
    git
    helix
    nautilus
    # programs the niri default binds call
    alacritty fuzzel waybar swaylock playerctl brightnessctl
  ];

  system.stateVersion = "27.05";
}
