# nixos-config

A keyboard driven Linux laptop with nothing to memorise, kept in one Git repository. **Win+/** finds any key by what it does.

**[Try it, install it and learn to use it on the website.](https://khoryz666.github.io/nixos-config/)** This page is for changing it.

![Desktop](docs/screenshots/desktop.png)

## Change something

Edit `~/nixos-config`, then press **Win+S**. Make one change per save, so each one is easy to undo. To try a change without keeping it, choose **Try until restart**. To try it in a window first, run `nix run ~/nixos-config#vm`. That is a small copy of this desktop, new at each start, which borrows the programs of this laptop and fetches others only when you open them. The password is `changeme`.

| To change | Edit |
|---|---|
| programs, backups | `modules/software.nix`, or press **Win** and type `add blender`. Names are at [search.nixos.org](https://search.nixos.org/packages) |
| a program nixpkgs does not have ready made, what a USB drive opens | `pkgs/` |
| shortcuts, display scale | `niri/config.kdl` |
| editor, shell, terminal, Git | `helix/`, `nushell/`, `ghostty/`, `git/`. These apply at once |
| Zed, its extensions | `zed/`. Applies at once |
| the Windows 11 VM: memory, display | `quickemu/windows-11.conf`. Applies at the next start of the VM |
| the disposable browser VM | `quickemu/browser.nix`, then build its disk with the command at the top of that file. Its VPN is `quickemu/browser-vpn.conf`, without the key |
| panels and bar | `noctalia/plugins/desk/`. Read the rules in its `plugin.toml` first |
| wallpaper and desktop colours | `modules/home.nix` for the day and night wallpapers, `noctalia/palettes/Hongye.json` for the palette, and `[theme]` in `noctalia/config.toml`. Light by day and dark by night: `mode` |
| the day and night logo | `logo/`. Shown as your picture in the control centre and on the login screen |
| boot, users, sound, power, the desktop and code fonts | `modules/system.nix` |
| what the trial window has | `modules/vm.nix` |
| Chinese input and Chinese fonts | `modules/chinese.nix` |
| ThinkPad model, snapshots, disk layout | `modules/laptop.nix`, `modules/disk.nix` |
| commands behind the panels | `bin/` |
| the phone: its apps and settings | [android-config](https://github.com/khoryz666/android-config), which Settings > Set up phone fetches and runs. What Open does with it is in `bin/phone.sh` |
| AI tools | `agents/` (shared skills, rules, MCP and policy) and `opencode/` (OpenCode settings). See `agents/README.md` |
| the website | `site/`. It goes online with each push |

![Applying a change](docs/change-flow.drawio.svg)

This repository is public. Win+S refuses anything that looks like a private key or token. If it stops something harmless, end that line with the comment `gitleaks:allow`.

## Edited on GitHub

This is made for one laptop, and GitHub is its copy. A change made on GitHub itself is taken in at the next save. If it touches the same lines as your own change, the save stops. Join them in a terminal, then save again:

```sh
cd ~/nixos-config
git stash
git pull --rebase
git stash pop   # marks the lines to choose from
```

## Make it yours

1. Fork this repository.
2. Change `username` and `github` in `flake.nix`, your name in `git/config`, `time.timeZone` in `modules/system.nix` and `[location]` in `noctalia/config.toml`. For your own phone, fork android-config too and change `github` in `bin/phone.sh`.
3. Swap in your model from [nixos-hardware](https://github.com/NixOS/nixos-hardware) in `modules/laptop.nix`.
4. Follow the [install steps](https://khoryz666.github.io/nixos-config/install.html) with your fork's address and your user name.

## Rolling release

This follows `nixos-unstable` and the newest stable kernel, so there is no release to move to. No version is chosen by hand anywhere: an update brings the newest of everything, once a week by itself or from Settings > Updates, and `flake.lock` records what it brought, so it can be undone.

- If the build fails, nothing changes. The error names the option at fault.
- If an update misbehaves, pick the previous entry in the boot menu. It shows for three seconds: an arrow key stops the countdown.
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
bt list | jq            # Bluetooth devices in Open
phone list | jq         # the phone in Open
save log                # why the last save stopped
```

Noctalia logs to `~/.cache/noctalia/noctalia.log`, and saving a `.luau` file reloads that panel at once. If every panel is broken, Win+T still opens a terminal and Win+Shift+S still saves from it.
