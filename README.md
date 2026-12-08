# nixos-config

My NixOS machines and the app configs they use, in one repo.

| Folder | What it holds |
|---|---|
| `hosts/<name>/` | per-machine settings and `hardware-configuration.nix` |
| `modules/system.nix` | system settings shared by every host |
| `modules/home.nix` | Home Manager, links the app folders into `~/.config` |
| `git/`, `helix/`, `nushell/`, `niri/`, `opencode/`, `wezterm/`, `waybar/`, `fuzzel/`, `swaylock/`, `fcitx5/` | plain config files, themed ayu (fcitx5 uses ayu light) |
| `nautilus/` | a Home Manager module, since Nautilus keeps settings in dconf |

## Use it

```sh
git clone git@github.com:khoryz666/nixos-config.git ~/nixos-config
sudo nixos-rebuild switch --flake ~/nixos-config#vm
```

A new machine needs its own host folder. Copy `hosts/vm`, replace
`hardware-configuration.nix` with the one from `/etc/nixos`, and add it to
`nixosConfigurations` in `flake.nix`.

## Without Nix

The app folders are plain files, so on another distro symlink them:

```sh
ln -s ~/nixos-config/helix ~/.config/helix
```

## Testing in the libvirt VM

The host shares this repo to the VM over virtiofs with the tag `nixcfg`, and the
VM mounts it at `/mnt/nixcfg`. Edit on the host, then in the VM run
`sudo nixos-rebuild switch --flake /mnt/nixcfg#vm`.
