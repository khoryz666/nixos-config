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
| [Noctalia Greeter](https://docs.noctalia.dev/greeter/) on greetd | graphical login screen in Noctalia's look |
| [niri](https://github.com/YaLTeR/niri) | the desktop itself, a scrolling tiling compositor. Windows open side by side in an endless row |
| [Noctalia](https://noctalia.dev) | the desktop shell: top bar with Wi-Fi, Bluetooth, volume and battery menus, app launcher, notifications, volume and brightness popups, lock screen (after 5 minutes idle, screen off after 10), night light, clipboard history, admin password prompts and the power menu. Plugins add the searchable shortcut list (Super+Shift+/), display settings, USB drives and a Wallhaven browser for adding wallpapers |
| [Luciole](https://github.com/noctalia-dev/luciole) | file manager (Super+E) and the Open/Save file picker for other apps |
| fcitx5 with Rime | Chinese input (Wanxiang pinyin with its grammar model) |
| PipeWire, NetworkManager, BlueZ, CUPS, SANE | sound, network, Bluetooth, printing and scanning (Document Scanner, USB or network scanners) |
| fprintd | fingerprint for sudo, admin prompts and the lock screen. The login screen keeps the password, which unlocks the keyring |
| power-profiles-daemon, upower | power modes and battery information |
| `bin/welcome` | first-login setup for Wi-Fi, Bluetooth, GitHub, opencode, Claude Code, app sign-ins, Syncthing and the backup drive |
| `bin/settings` | control panel that opens every settings tool, using Noctalia's own panels and settings window for network, Bluetooth, sound, power and the desktop |
| Celluloid, File Roller | video and music player, archive manager: the files a browser cannot open. Pictures and PDFs open in Chrome |
| Btrfs Assistant | browse the snapper snapshots and restore files from them (Settings > Restore files) |
| `bin/apply` | Super+Shift+S: show the diff, commit, build, push and switch |
| Home Manager | links the app config folders in this repo into `~/.config` and carries the dconf settings |
| disko | partitions, encrypts and formats the disk during install |
| btrfs and snapper | compressed subvolumes and automatic hourly, daily, weekly and monthly snapshots of `/` and `/home` |
| nix-flatpak | Flatpak apps declared in `modules/software.nix`, installed at rebuild |
| Syncthing | syncs `~/Documents` with the other machine, declared in `modules/software.nix` |
| restic | daily backups to a labelled USB drive you keep somewhere else, including Wi-Fi and SSH state |

Each start shows a random wallpaper from a fixed set of 11 calm 4K pictures
(listed in `modules/home.nix`). Noctalia colours the bar, the login screen,
window borders, GTK apps, Luciole, WezTerm, Helix, opencode, the Chinese input
window from that wallpaper. Apps are listed in
`modules/software.nix`.

## How it fits together

![How it fits together](docs/architecture.drawio.svg)

`flake.nix` pins every input and builds one system per folder in `hosts/`. Each
build merges the host's hardware profile with the shared modules and becomes a
NixOS generation. Every generation is a boot menu entry, so a bad change rolls
back with a reboot.

At boot, the Noctalia greeter starts niri. niri starts Noctalia, Welcome and
Chinese input. systemd starts the user services next to it. Noctalia's bar opens
the power menu; the keyboard shortcuts open Settings, the shortcut list and the
power menu.

There is no automatic update loop. A change reaches GitHub and the running
machine only when you press Super+Shift+S. That opens a terminal showing the
diff, asks to continue, then commits, builds, pushes and runs
`nixos-rebuild switch`. Old generations stay in the boot menu for 14 days,
until the weekly cleanup removes them.

Package updates are manual too. A weekly notification says when `flake.lock`
is a week old, and its Update now button runs the same step as Settings >
Updates. Settings > Updates runs `nix flake update`,
rebuilds from the new `flake.lock` and updates Flatpak apps. The next
Super+Shift+S commits that lock file with the change.

| Path | What it holds |
|---|---|
| `flake.nix` | inputs and one `nixosConfigurations.<host>` per folder in `hosts/` |
| `hosts/<host>/` | hardware profile, disk layout and that machine's display settings |
| `modules/system.nix` | boot, users, desktop services, power |
| `modules/software.nix` | apps, dev tools, containers, VMs, Flatpak, Syncthing, restic |
| `modules/chinese.nix` | Rime input, CJK fonts, locale |
| `modules/home.nix` | Home Manager, app configs, `bin/` scripts, user services |
| `git/`, `helix/`, `nushell/`, `niri/`, `opencode/`, `wezterm/`, `noctalia/`, `vscodium/` | plain config files |
| `bin/` | `welcome`, `settings`, `backup-setup`, `apply`, `checkout` |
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
6. Partition, encrypt, format and mount the disk from `hosts/thinkpad/disk.nix`.
   `#thinkpad` fits any ThinkPad with UEFI and an NVMe SSD, AMD or Intel.
   disko asks for a LUKS passphrase twice and keeps it for every boot. The
   path is `/dev/nvme0n1`; an older ThinkPad with a SATA SSD uses `/dev/sda`
   (check with `lsblk`), so change it in `disk.nix` first.

   ```sh
   sudo nix --experimental-features 'nix-command flakes' run github:nix-community/disko/latest -- \
     --mode destroy,format,mount --flake github:khoryz666/nixos-config#thinkpad
   ```

7. Install. This builds onto the new disk, not into the live USB's memory, so
   it is the safer choice on a machine with little RAM.

   ```sh
   sudo nixos-install --flake github:khoryz666/nixos-config#thinkpad --no-root-passwd
   ```

8. Reboot and remove the stick.

## First login

Log in as `hongye` with the password `changeme`. The Welcome dialog then lists
the remaining setup, starting with a new password.

- a new password, in place of `changeme`
- Wi-Fi
- Bluetooth devices
- a fingerprint, on a machine with a reader
- GitHub sign-in. `gh` creates an SSH key and adds it to the account, which
  also lets Super+Shift+S push
- opencode and Claude Code sign-in
- your files, by pairing this machine in Syncthing
- a restic password for the USB backup drive
- apps with their own accounts, such as Steam, Chrome, Telegram and Discord
- web apps such as WhatsApp and Teams, installed from Chrome as apps

Each step opens its own window. Welcome is in the app launcher (Super+D) to run
again later. Secrets are never stored in this repo; each machine signs in again.

## Daily use

| Keys | What it does |
|---|---|
| Super+D | open an app |
| Super+T | terminal |
| Super+E | files |
| Super+X | Settings |
| Super+Shift+S | show the diff, commit, build, push and switch |
| Super+Shift+/ | every shortcut, searchable |
| Super+Ctrl+V | clipboard history |
| Ctrl+Alt+Delete | lock, log out, restart, shut down |

Settings opens Wi-Fi, Bluetooth, sound, power, fingerprint, displays, Noctalia's own
settings window, wallpaper, printers, USB drives, snapshot restore, updates,
backups and this configuration. Only the password, fingerprint, backup and update steps
open a terminal, to show their progress.

## Backups

Syncthing moves files between machines and snapper keeps snapshots on the same
disk. Neither survives a lost or stolen laptop, so restic also writes to a USB
drive you keep somewhere else. A drive in the same bag only protects against a
failed disk.

1. Format one partition on the drive as ext4 with the label `backup`, once:

   ```sh
   sudo mkfs.ext4 -L backup /dev/sdX1
   ```

2. Plug it in and run Welcome > Back up this machine, or `backup-setup`. It asks
   for a restic password, keeps it in `/etc/restic/password`, runs the first
   backup and prints the restore commands. Write the password down somewhere
   other than the laptop: without it, the drive cannot be restored.

The daily timer backs up while the drive is plugged in, and the service also
starts as soon as you plug it in. It covers your home (except `~/nixos-config`,
which GitHub holds), Wi-Fi connections, SSH host keys and Bluetooth pairings,
and skips caches, Steam, Flatpak apps, containers and `~/Downloads`. Restore
from the drive alone:

```sh
sudo mount /dev/disk/by-label/backup /mnt/backup
sudo restic -r /mnt/backup/restic restore latest --target /
```

A file deleted or changed in the last few hours, days or months comes back
from the snapper snapshots without the drive: Settings > Restore files from a
snapshot opens Btrfs Assistant.

## Change the system

Every machine keeps its checkout in `~/nixos-config`. The app config files in
`~/.config` link straight into it, so an edit by hand or by the app itself is a
git change.

- **Programs from Nix** go in `modules/software.nix`. Super+Shift+S applies
  them.
- **Flatpak apps** go in `services.flatpak.packages` in `modules/software.nix`,
  for example `"org.mozilla.firefox"`. They install at the next rebuild and
  update on later rebuilds.
- **Rust** comes from a per-project dev shell, not a global toolchain. In a
  Rust project, add a `flake.nix` with `devShells.default = pkgs.mkShell {
  packages = [ pkgs.cargo pkgs.rustc ]; };` and an `.envrc` containing
  `use flake`. direnv loads it when you enter the directory.
- **GUI settings** go in Home Manager's `dconf.settings`, in `modules/home.nix`. `programs.dconf.enable` in `modules/system.nix` makes
  them load.
- **VSCodium** settings and keybindings live in `vscodium/`. Extensions go in
  `programs.vscodium.profiles.default.extensions` in `modules/home.nix`, as
  nixpkgs packages.
- **Noctalia** settings changed in its own window land in
  `noctalia/settings.toml` through a link, so they are git changes too.
- **Displays** that should survive logout go in `hosts/<host>/niri-output.kdl`,
  for example `output "eDP-1" { scale 1.25; }`. Changes made in Settings > Displays
  last only until logout.
- **Secrets** are not in the repo. Re-sign in through Welcome after a reinstall.
- **Your files** are not in the repo either. Syncthing syncs `~/Documents`
  between machines; declare it in `modules/software.nix`. Restic copies the
  whole home, Wi-Fi and SSH state to the backup drive (see Backups above).

At Super+Shift+S the script refuses to commit a change that looks like a
private key or token, because the repo is public. It builds before it pushes,
and a failed build undoes the commit, so `main` never gets a config that does
not build. If the push fails, the commit stays on the machine and the rebuild
still runs. A failed push is solved with the GitHub sign-in from Welcome.

Updates are manual, with a weekly reminder. Settings > Updates, or System
configuration > Fetch package updates, runs `nix flake update`, `nixos-rebuild switch` and `flatpak update`.
CI only lints and evaluates the flake; it never pushes a commit or a branch.

## New computer

1. Install as above. Any ThinkPad installs `#thinkpad` as it is. To pick up a
   model's own quirks, swap `lenovo-thinkpad` in `hosts/thinkpad/default.nix`
   for that model's nixos-hardware profile. For another brand, copy
   `hosts/thinkpad` to `hosts/<name>`, swap the [nixos-hardware](https://github.com/NixOS/nixos-hardware)
   profile for that model, or paste in the output of
   `nixos-generate-config --show-hardware-config`. Add
   `nixosConfigurations.<name> = mkHost "<name>";` to `flake.nix`, put that
   machine's display settings in `hosts/<name>/niri-output.kdl`, and install
   with `#<name>`. Set the disk in `disk.nix` if it is not `/dev/nvme0n1`.
2. Log in and run Welcome. Sign in to GitHub, the AI tools and your apps.
3. Restore your files from the USB backup drive (`restore` commands under
   Backups), or pair this machine in Syncthing to get `~/Documents` back.

Nothing is reinstalled behind your back.

## Without Nix

The app folders are plain files, so on another distro symlink them.

```sh
ln -s ~/nixos-config/helix ~/.config/helix
```
