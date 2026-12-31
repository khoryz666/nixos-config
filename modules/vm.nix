# This desktop in a window, to try a change or walk through Setup as on a new laptop:
#   nix run ~/nixos-config#vm
# Log in with the password changeme. Closing the window throws everything away.
#
# INTENT
# - Light. It reads the programs of the laptop it runs on instead of copying them, has
#   no disk of its own, and leaves out software.nix, chinese.nix and the ThinkPad.
# - Nothing big is fetched before it is used. The heavy programs that the desktop
#   itself names are small stand-ins here, which fetch the real one when started. Any
#   other program: `nix run nixpkgs#blender`.
# - What this cannot test: the installer, the disk, Wi-Fi, sleep and the fingerprint.
{ pkgs, lib, modulesPath, username, ... }:
{
  imports = [ (modulesPath + "/virtualisation/qemu-vm.nix") ];

  virtualisation = {
    diskImage = null; # in memory, so every start is a first start
    memorySize = 6144; # MB. Files and fetched programs live in it too
    cores = 4;
    # The very one quickemu uses (software.nix), so the laptop has it already.
    qemu.package = pkgs.qemu.override { smbdSupport = true; };
    # niri needs a graphics card. The window takes the Win key while the mouse is in it.
    qemu.options = [ "-vga none" "-device virtio-vga-gl" "-display gtk,gl=on,grab-on-hover=on,zoom-to-fit=on" ];
  };

  nixpkgs.overlays = [
    (final: _: lib.genAttrs [ "obsidian" "opencode" "playwright-mcp" "system-config-printer" ] (name:
      final.writeShellScriptBin name ''
        echo "Fetching ${name}. This happens once for each start of the VM." >&2
        NIXPKGS_ALLOW_UNFREE=1 exec nix run --impure nixpkgs#${name} -- "$@"
      ''))
  ];

  # What the panels and the terminal are drawn with, from chinese.nix.
  fonts.packages = [ (pkgs.ibm-plex.override { families = [ "sans" ]; }) pkgs.jetbrains-mono ];

  # No hardware here, and nothing to keep tidy.
  hardware.enableRedistributableFirmware = lib.mkForce false;
  services.fwupd.enable = lib.mkForce false;
  services.printing.enable = lib.mkForce false;
  nix.gc.automatic = lib.mkForce false;
  nix.optimise.automatic = lib.mkForce false;

  home-manager.users.${username} = {
    # The weekly update would build a whole system in here.
    systemd.user.timers.nixos-config-update.Install.WantedBy = lib.mkForce [ ];
    # The list for "add NAME" reads all of nixpkgs. bin/add-program.sh leaves one alone that is there.
    home.file.".cache/nixos-config/packages-${(lib.importJSON ../flake.lock).nodes.nixpkgs.locked.rev}.tsv".text =
      "hello\tPrograms are not listed in the VM\n";
  };
}
