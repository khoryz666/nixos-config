# nixos-config

My whole operating system in one repo: install it on a new computer and get the
same programs, settings and shortcuts back.

| Path | What it holds |
|---|---|
| `flake.nix` | one `nixosConfigurations.<host>` per folder in `hosts/` |
| `hosts/<host>/` | per-machine hardware and disk layout (disko) |
| `modules/system.nix` | system settings shared by every host |
| `modules/software.nix` | apps, dev tools, containers, VMs, Flatpak |
| `modules/chinese.nix` | Rime input, CJK fonts, locale |
| `modules/home.nix` | Home Manager: links the app folders into `~/.config`, installs `bin/` |
| `git/`, `helix/`, `nushell/`, `niri/`, `opencode/`, `wezterm/`, `waybar/`, `fuzzel/`, `swaylock/`, `fcitx5/` | plain config files, themed ayu |
| `nautilus/` | Home Manager module (Nautilus keeps settings in dconf) |
| `bin/` | `welcome`, `settings`, `shortcuts`, `wallpaper`, `power-menu` |

## Install

Boot the NixOS installer, connect to the internet, then (this wipes the disk):

```sh
sudo nix --experimental-features 'nix-command flakes' run github:nix-community/disko/latest#disko-install -- \
  --flake github:khoryz666/nixos-config#thinkpad --disk main /dev/nvme0n1
```

Reboot, log in as `hongye` with password `changeme`, and pick a new password.
The Welcome dialog then walks through Wi-Fi, Bluetooth, GitHub sign-in (`gh`
creates the SSH key), getting this repo into `~/nixos-config`, and opencode.

A different computer needs its own host: copy `hosts/thinkpad`, swap the
[nixos-hardware](https://github.com/NixOS/nixos-hardware) profile for that model
(or paste the output of `nixos-generate-config --show-hardware-config`), set the
disk in `disk.nix`, and add `nixosConfigurations.<host> = mkHost "<host>";` to `flake.nix`.

## Daily use

- **Settings** (Super+X, or the bar's top right): Wi-Fi, Bluetooth, sound,
  displays, printers, disks, power mode, wallpaper, updates, this configuration.
- **Shortcuts** (Super+Shift+/): every shortcut in a searchable list.
- **Updates** are automatic and daily: the system and Nix apps from the stable
  channel (`system.autoUpgrade`), then Flatpak apps. Every update is a boot menu
  entry, so an older one can be booted if something breaks.
- **Changing the system**: edit `~/nixos-config`, then Settings > System
  configuration to apply now, or commit and push; every machine picks pushed
  changes up at its next daily update (which also replaces anything applied
  only locally). CI checks each push evaluates.

## Without Nix

The app folders are plain files, so on another distro symlink them:

```sh
ln -s ~/nixos-config/helix ~/.config/helix
```
