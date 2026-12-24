# nixos-config

A keyboard driven Linux laptop with nothing to memorise, kept in one Git repository.

**[Try it, install it and learn to use it on the website.](https://khoryz666.github.io/nixos-config/)** This page is for changing it.

![Desktop](docs/screenshots/desktop.png)

## Change something

Edit `~/nixos-config`, then press **Win+S**. Make one change per save, so each one is easy to undo. To try a change without keeping it, choose **Try until restart**.

| To change | Edit |
|---|---|
| programs, Flatpak apps, backups | `modules/software.nix`, or press **Win** and type `add blender`. Names are at [search.nixos.org](https://search.nixos.org/packages) |
| a program nixpkgs does not have ready made | `pkgs/` |
| shortcuts | `niri/config.kdl` |
| editor, shell, terminal, Git | `helix/`, `nushell/`, `ghostty/`, `git/`. These apply at once |
| Zed, its extensions | `zed/`. Applies at once |
| the Windows 11 VM: memory, display | `quickemu/windows-11.conf`. Applies at the next start of the VM |
| panels, bar and key line | `noctalia/plugins/desk/`. Read the rules in its `plugin.toml` first |
| wallpaper and desktop colours | `noctalia/wallpaper.svg` |
| boot, users, sound, power | `modules/system.nix` |
| Chinese input and fonts | `modules/chinese.nix` |
| disk layout and display scale | `hosts/thinkpad/` |
| commands behind the panels | `bin/` |
| AI tools | `opencode/`, which has its own README |
| the website | `site/`. It goes online with each push |

![Applying a change](docs/change-flow.drawio.svg)

This repository is public. Win+S refuses anything that looks like a private key or token. Each save records the laptop's model name, such as `t14-gen-3-1a2b`. To use another name, put it in `~/.local/state/nixos-config/machine` before the first save.

## Make it yours

1. Fork this repository.
2. Change `username` and `github` in `flake.nix`, your name in `git/config`, `time.timeZone` in `modules/system.nix` and `[location]` in `noctalia/config.toml`.
3. Not a ThinkPad? Copy `hosts/thinkpad` to `hosts/<name>`. Swap in your model from [nixos-hardware](https://github.com/NixOS/nixos-hardware), set the disk in `disk.nix`, and add `nixosConfigurations.<name> = mkHost "<name>";` to `flake.nix`.
4. Follow the [install steps](https://khoryz666.github.io/nixos-config/install.html) with your fork's address and your user name. For a host of your own, add its name to the command: `nix --experimental-features 'nix-command flakes' run github:you/nixos-config -- <name>`.

## Rolling release

This follows `nixos-unstable` and the newest stable kernel, so there is no release to move to. Settings > Updates brings everything.

- If the build fails, nothing changes. The error names the option at fault.
- If an update misbehaves, pick the previous entry in the boot menu.
- Leave `system.stateVersion` and `home.stateVersion` alone. They record the first install, not the current version.

## Factory reset

Settings > Factory reset, or `factory-reset` in a terminal, erases your files and sign-ins and keeps the system. It needs no USB stick. To give the laptop to someone else, use the USB installer instead, because it also sets a new disk passphrase.

## Fix a panel

![How it fits together](docs/architecture.drawio.svg)

The panels only draw. The commands in `bin/` do the work and answer in JSON. Run the command first. If its answer is right, the fault is in the panel's `.luau` file.

```sh
save status | jq        # Save, the bar and History
settings values | jq    # Settings
setup status            # Setup
bt list | jq            # Bluetooth
save log                # why the last save stopped
git for-each-ref refs/kept   # your side of each clash between two laptops
```

Noctalia logs to `~/.cache/noctalia/noctalia.log`, and saving a `.luau` file reloads that panel at once. If every panel is broken, Win+T still opens a terminal and Win+Shift+S still saves from it.
