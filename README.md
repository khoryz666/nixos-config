# nixos-config

My whole operating system in one repo. It turns a stock NixOS install into a
complete desktop with my programs, settings, shortcuts and themes. A new
computer gets the same system back with two install commands and a short
setup dialog.

![Desktop](docs/screenshots/desktop.png)

| | |
|---|---|
| ![Login](docs/screenshots/login.png) | ![Welcome](docs/screenshots/welcome.png) |
| ![Settings](docs/screenshots/settings.png) | ![Shortcuts](docs/screenshots/shortcuts.png) |

## From stock NixOS to this system

Stock NixOS without a desktop boots to a text console. It has systemd, a
network stack and the Nix package manager, and nothing else. Everything below
comes from this repo.

| Component | What it adds |
|---|---|
| [GDM](https://gitlab.gnome.org/GNOME/gdm) | graphical login screen |
| [niri](https://github.com/YaLTeR/niri) | the desktop itself, a scrolling tiling compositor. Windows open side by side in an endless row |
| [waybar](https://github.com/Alexays/Waybar) | top bar with workspaces, clock, tray, volume, network, Bluetooth, battery, settings and power |
| nm-applet, blueman | Wi-Fi and Bluetooth menus in the tray |
| mako | desktop notifications |
| swayosd | volume and brightness popup for the media keys |
| polkit-gnome | password prompt when an app needs admin rights |
| swayidle, swaylock, gammastep | lock after 5 minutes, screen off after 10, night light |
| fuzzel | app launcher, clipboard history and power menu |
| fcitx5 with Rime | Chinese input (Wanxiang pinyin with its grammar model) |
| PipeWire, NetworkManager, BlueZ, CUPS | sound, network, Bluetooth and printing |
| power-profiles-daemon, upower | power modes and battery information |
| `bin/welcome` | first-login setup for Wi-Fi, Bluetooth, GitHub, opencode, Claude Code, Rust and app sign-ins |
| `bin/settings` | control panel that opens every settings tool |
| `bin/shortcuts` | every keyboard shortcut in one searchable list |
| `bin/wallpaper` | a random calm 4K wallpaper at each login, from a cache of five that gains one new wallhaven picture per login |
| Home Manager | links the app config folders in this repo into `~/.config` |
| disko | partitions and formats the disk during install |
| `system.autoUpgrade`, Flatpak timer | daily updates for the system, apps and Flatpak apps |
| `bin/config-sync` | commits and pushes every change on this machine at shutdown |

The look is ayu dark throughout. Apps are listed in `modules/software.nix`.

## How it fits together

![How it fits together](docs/architecture.drawio.svg)

`flake.nix` pins every input and builds one system per folder in `hosts/`. Each
build merges the host's hardware profile with the shared modules and becomes a
NixOS generation. Every generation is a boot menu entry, so a bad change rolls
back with a reboot.

At boot, GDM starts niri. niri starts the bar, wallpaper, Welcome, Chinese input,
idle lock and clipboard history. systemd starts the user services next to it.
The bar and the keyboard shortcuts open Settings, the shortcut list and the
power menu.

Every day the machine fetches this repo from GitHub, rebuilds it with the newest
NixOS 26.11 packages and updates Flatpak apps. Only pushed commits reach it.

| Path | What it holds |
|---|---|
| `flake.nix` | inputs and one `nixosConfigurations.<host>` per folder in `hosts/` |
| `hosts/<host>/` | hardware profile and disk layout |
| `modules/system.nix` | boot, users, desktop services, power, daily update |
| `modules/software.nix` | apps, dev tools, containers, VMs, Flatpak |
| `modules/chinese.nix` | Rime input, CJK fonts, locale |
| `modules/home.nix` | Home Manager, app configs, `bin/` scripts, user services |
| `git/`, `helix/`, `nushell/`, `niri/`, `opencode/`, `wezterm/`, `waybar/`, `fuzzel/`, `swaylock/`, `fcitx5/` | plain config files |
| `nautilus/` | Home Manager module (Nautilus keeps settings in dconf) |
| `bin/` | `welcome`, `settings`, `shortcuts`, `wallpaper`, `power-menu`, `config-sync` |
| `state/` | software and GUI settings recorded by `config-sync`, reinstalled on every machine |
| `docs/` | screenshots and the diagram above |

## Install

The steps below wipe the whole disk.

1. Download the GNOME installer ISO from [nixos.org/download](https://nixos.org/download/#nixos-iso).
2. Write it to a USB stick of 4 GB or more. On Linux, find the stick with
   `lsblk` and run the command below with its name. On Windows, use
   [Rufus](https://rufus.ie) in DD mode.

   ```sh
   sudo dd if=nixos-graphical-*.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```

3. In the firmware setup (F1 on a ThinkPad), turn off Secure Boot. NixOS boots
   with systemd-boot, which is not signed.
4. Plug in the stick, press F12 at power on and pick it.
5. In the live desktop, connect to Wi-Fi from the top right corner and open a
   terminal.
6. Partition, format and mount the disk from `hosts/thinkpad/disk.nix`.

   ```sh
   sudo nix --experimental-features 'nix-command flakes' run github:nix-community/disko/latest -- \
     --mode destroy,format,mount --flake github:khoryz666/nixos-config#thinkpad
   ```

7. Install. This builds onto the new disk, not into the USB's memory, and takes
   a while.

   ```sh
   sudo nixos-install --flake github:khoryz666/nixos-config#thinkpad --no-root-passwd
   ```

8. Reboot and remove the stick.

## First login

Log in as `hongye` with the password `changeme`. GDM then asks for `changeme`
once more and for a new password twice. After that the Welcome dialog lists the
remaining setup.

- Wi-Fi
- Bluetooth devices
- GitHub sign-in. `gh` creates an SSH key and adds it to the account, which
  also lets `config-sync` push
- opencode and Claude Code sign-in
- the Rust toolchain
- apps with their own accounts, such as Steam, Chrome, Telegram and Discord

Each step opens its own window. Welcome is in the app launcher (Super+D) to run
again later.

## Daily use

| Keys | What it does |
|---|---|
| Super+D | open an app |
| Super+T | terminal |
| Super+E | files |
| Super+X | Settings |
| Super+Shift+/ | every shortcut, searchable |
| Super+Ctrl+V | clipboard history |
| Ctrl+Alt+Delete | lock, log out, restart, shut down |

Settings opens Wi-Fi, Bluetooth, sound, displays, printers, disks, power mode,
wallpaper, updates and this configuration.

## Change the system

Every machine keeps its checkout in `~/nixos-config`. The app config files in
`~/.config` link straight into it, so an edit by hand or by the app itself is a
git change.

- **Programs from Nix** go in `modules/software.nix`. Settings, System
  configuration, Apply now runs `sudo nixos-rebuild switch --flake ~/nixos-config`.
- **Flatpak apps** installed from Software, pipx apps and Rust toolchains are
  recorded in `state/` and installed on every machine.
- **GUI settings** stored in dconf are recorded in `state/dconf.ini` and loaded
  once on a new machine.

At shutdown or logout `config-sync` records all of this, commits it, checks
that the system still evaluates, pulls other machines' commits and pushes. The
next daily update brings the change to every machine. A push needs the GitHub
sign-in from Welcome. The last result shows in Settings, System configuration,
and a failed push shows as a notification at the next login.

`config-sync` does not push in these cases, and keeps the commits locally.

- The machine is offline. The next shutdown tries again.
- The configuration no longer evaluates. The error is in `.git/sync-eval.log`.
- This machine and GitHub changed the same lines. Merge them in `~/nixos-config`.
- A change looks like a private key or token. Nothing is committed. This repo is
  public.

CI checks that every host still builds and every script passes shellcheck.

## New computer

1. Copy `hosts/thinkpad` to `hosts/<name>`.
2. Swap the [nixos-hardware](https://github.com/NixOS/nixos-hardware) profile for
   that model, or paste in the output of `nixos-generate-config --show-hardware-config`.
3. Set the disk in `disk.nix`.
4. Add `nixosConfigurations.<name> = mkHost "<name>";` to `flake.nix` and push.
5. Install as above with `#<name>`.

## Without Nix

The app folders are plain files, so on another distro symlink them.

```sh
ln -s ~/nixos-config/helix ~/.config/helix
```
