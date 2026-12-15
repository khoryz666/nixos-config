# nixos-config

A complete Linux desktop for programmers, kept in one Git repository. Two
commands install it on a laptop, and a short checklist sets it up on first
login. The same repository rebuilds the same system on the next laptop.

![Desktop](docs/screenshots/desktop.png)

| | |
|---|---|
| ![Login](docs/screenshots/login.png) | ![Welcome](docs/screenshots/welcome.png) |
| ![Settings](docs/screenshots/settings.png) | ![Shortcuts](docs/screenshots/shortcuts.png) |

## Coming from Ubuntu or Fedora

The system runs on [NixOS](https://nixos.org). The browser, terminal, Git,
Wi-Fi and printing work as on any Linux. What differs is how the system
changes. On Ubuntu, commands change the system in place. Here, the files in
this repository describe the whole system, and the system is rebuilt from
them. This means that a broken change is undone with a reboot.

| On Ubuntu or Fedora | Here |
|---|---|
| `apt install` / `dnf install` | add the name to `modules/software.nix`, press Super+Shift+S |
| `apt upgrade` / `dnf upgrade` | Settings > Updates |
| editing `/etc` | edit this repository. Hand edits in `/etc` are lost |
| a broken update | pick the previous entry in the boot menu |
| Timeshift | Settings > Restore files from a snapshot |
| GNOME | [niri](https://github.com/YaLTeR/niri), windows side by side in a scrolling row, with the [Noctalia](https://noctalia.dev) bar |
| bash | [nushell](https://www.nushell.sh). bash scripts still run |
| Docker | Podman. The `docker` command works, without root |
| `.deb` / `.rpm` downloads | Flatpak or AppImage |
| `rustup`, `nvm`, `pyenv` | one dev shell per project, see [Programming](#programming) |

You do not need to learn the Nix language to use it. Adding a program is one
word in a list.

## Install

![Install and first login](docs/install-flow.drawio.svg)

This wipes the laptop's disk. It fits any ThinkPad with an NVMe SSD. For other
laptops, read [Other computers](#other-computers) first.

1. Download the **GNOME** ISO from
   [nixos.org/download](https://nixos.org/download/#nixos-iso). Write it to a
   USB stick with Fedora Media Writer, or [Rufus](https://rufus.ie) in DD mode
   on Windows.
2. Turn off **Secure Boot** in the firmware setup (F1 at power on).
3. Boot the stick (F12 at power on). Connect to Wi-Fi in the top right corner
   and open a terminal.
4. Wipe and encrypt the disk. It asks for a disk passphrase, which you then
   type at every boot.

   ```sh
   sudo nix --experimental-features 'nix-command flakes' run github:nix-community/disko/latest -- \
     --mode destroy,format,mount --flake github:khoryz666/nixos-config#thinkpad
   ```

5. Install. This takes a while.

   ```sh
   sudo nixos-install --flake github:khoryz666/nixos-config#thinkpad --no-root-passwd
   ```

6. Reboot and remove the stick.

An older ThinkPad with a SATA SSD calls its disk `/dev/sda`, not
`/dev/nvme0n1`. Check with `lsblk` and change `hosts/thinkpad/disk.nix` before
step 4.

## First login

1. Type the disk passphrase.
2. Log in as `hongye`, password `changeme`.
3. **Welcome** opens with a checklist. Press OK. Each ticked step opens its own
   window, starting with a new password.

Sign in to GitHub at least, because that lets the laptop save changes. Skip the
rest if you like and run Welcome again later from the app launcher (Super+D).

## Daily use

Super is the Windows key. Ctrl+Space switches to Chinese pinyin input.

| Keys | What it does |
|---|---|
| Super+D | open an app |
| Super+T | terminal |
| Super+E | files |
| Super+X | Settings (Wi-Fi, sound, displays, printers, updates, backups and more) |
| Super+Shift+/ | every shortcut, searchable |
| Super+Shift+S | apply your changes to the system |
| Print | screenshot of an area, saved to `~/Pictures/Screenshots` and copied |
| Ctrl+Alt+Delete | lock, log out, restart, shut down |

### Windows

Windows never overlap. Each new window opens to the right of the current one,
in a row wider than the screen, and the view scrolls to follow focus. There is
no minimise. Move away from a window and come back to it later.

| Keys | What it does |
|---|---|
| Super+Left / Right (or H / L) | focus the window to the left or right |
| Super+Ctrl+Left / Right | move the window left or right in the row |
| Super+R | cycle the width between a third, half and two thirds |
| Super+F | fill the screen width. Again to go back |
| Super+Shift+F | fullscreen |
| Super+Q | close the window |
| Super+O | overview of all windows and workspaces |
| Super+V | float the window above the row, like on Ubuntu |
| Super+U / I (or Page Down / Up) | switch workspace. Workspaces sit above and below each other |
| Super+Ctrl+U / I | move the window to the workspace below or above |
| Super+1 to 9 | go to workspace 1 to 9 |
| Super+, / Super+. | stack the next window under this one, or take it back out |
| Super+Up / Down | focus the window above or below in a stack |

Dragging with Super held moves a window. Swiping three fingers on the touchpad
scrolls the row and switches workspace.

## Change the system

![Applying a change](docs/change-flow.drawio.svg)

The repository lives in `~/nixos-config`. Edit it, then press
**Super+Shift+S**. A failed build changes nothing. With two laptops, each one
takes in the other's changes from GitHub first.

| To change | Edit |
|---|---|
| programs | `modules/software.nix`. Names are at [search.nixos.org](https://search.nixos.org/packages) |
| Flatpak apps | `services.flatpak.packages` in `modules/software.nix` |
| editor, shell, terminal, Git | `helix/`, `nushell/`, `wezterm/`, `git/`. These are the live files, so edits apply at once |
| VSCodium | `vscodium/`. Extensions go in `modules/home.nix` |
| shortcuts | `niri/config.kdl` |
| desktop look | Settings > Desktop, saved to `noctalia/settings.toml` |
| display scale | `hosts/thinkpad/niri-output.kdl`, such as `output "eDP-1" { scale 1.25; }` |

The repository is public, so Super+Shift+S refuses anything that looks like a
private key or token. Passwords stay on each laptop, and Welcome signs in
again after a reinstall.

## Programming

| Tool | Notes |
|---|---|
| Git, `gh` | signed in from Welcome |
| Helix | default `$EDITOR`, with language servers for Python, JS/TS, Nix, Bash, web formats, YAML, TOML and Markdown |
| VSCodium | open-source VS Code |
| Node.js, Python, Java runtime, gcc, make | for quick scripts |
| Podman | `docker` command and `podman compose`, rootless |
| virt-manager | virtual machines |
| Claude Code, opencode | AI coding assistants |
| ripgrep, fd, jq, tree, htop, OpenTofu | command-line tools |

Toolchains such as Rust or Go come per project, with the versions that project
needs. In a project folder, run

```sh
nix flake init -t my#rust   # or golang, python, npm, java, c, cpp, default
direnv allow
```

After that, entering the folder loads the tools, in the terminal and in
VSCodium. Add packages to the project's `flake.nix`. The templates live in
[nix-template](https://github.com/khoryz666/nix-template).

## Backups

| | Protects against | Restore |
|---|---|---|
| snapshots, hourly to monthly | a deleted or broken file | Settings > Restore files from a snapshot |
| Syncthing | the other laptop being away | `~/Documents` stays in sync. Pair in Welcome |
| USB drive | a lost or stolen laptop | commands below |

Only the USB drive survives losing the laptop, so keep it somewhere else. To
set it up, format it once with the label `backup` (find `sdX1` with `lsblk`).

```sh
sudo mkfs.ext4 -L backup /dev/sdX1
```

Then plug it in and run Welcome > Back up this machine. Write the backup
password down away from the laptop. After that, a backup runs daily while the
drive is plugged in. It covers your home folder, Wi-Fi, Bluetooth and SSH host
keys, and skips caches, `~/Downloads`, Steam and containers. To restore onto a
fresh install, run

```sh
sudo mount /dev/disk/by-label/backup /mnt/backup
sudo restic -r /mnt/backup/restic restore latest --target /
```

## Maintenance

| When | Do |
|---|---|
| weekly, when the reminder shows | Settings > Updates, then Super+Shift+S to save the new versions |
| monthly | plug in the backup drive. `sudo restic -r /mnt/backup/restic snapshots` lists the backups |
| every 6 months (May and November) | move to the new NixOS release, below |
| now and then | `fwupdmgr update` for firmware |

A bad update is undone by picking an older boot menu entry. Entries stay for
14 days.

### New NixOS release

1. In `flake.nix`, change `nixos-26.11` and `release-26.11` to the new version,
   such as `27.05`.
2. Run Settings > Updates.
3. If the build fails, the error names the option at fault. The
   [release notes](https://nixos.org/manual/nixos/stable/release-notes) say
   what replaced it.
4. Leave `system.stateVersion` and `home.stateVersion` as they are. They
   record the first install, not the current version.

Some workarounds remove themselves or ask for a review on update. The Noctalia
override in `modules/system.nix` stops applying once nixpkgs has the version it
pins. The Zotero line in `modules/software.nix` fails the build when the Firefox
engine inside Zotero changes version, so that the new one gets a look first.
`grep -rn "shortcut:" modules` lists the other known limits.

Noctalia's plugins (the shortcut list, displays, USB drives, Wallhaven) are
pinned in `modules/home.nix` and do not change with Settings > Updates. To
update them, put the latest commit in `rev` and an empty `hash = "";`. The
next build fails and prints the right hash to paste in.

### Iterating safely

- Make one change per Super+Shift+S. To undo it later, run
  `git revert <commit>` in `~/nixos-config` and press Super+Shift+S.
- To try a change without saving it, run
  `sudo nixos-rebuild test --flake ~/nixos-config`. A reboot undoes it.
- Look up settings at [search.nixos.org/options](https://search.nixos.org/options)
  and [Home Manager options](https://home-manager-options.extranix.com).
- GitHub checks every push with the same checks as
  `nix flake check --no-build`.

## Other computers

Any ThinkPad installs `#thinkpad` as it is. For another laptop, fork this
repository first, then

1. copy `hosts/thinkpad` to `hosts/<name>`.
2. In `hosts/<name>/default.nix`, swap the ThinkPad profile for your model's
   from [nixos-hardware](https://github.com/NixOS/nixos-hardware).
3. Set the disk in `hosts/<name>/disk.nix` if it is not `/dev/nvme0n1`.
4. Add `nixosConfigurations.<name> = mkHost "<name>";` to `flake.nix`.
5. Install with `#<name>` and your fork's URL.

To make the fork yours, also change these.

| What | Where |
|---|---|
| user name | `username` in `flake.nix` |
| Git name and email | `git/config` |
| GitHub repository | `modules/home.nix` and the install commands |
| time zone | `time.timeZone` in `modules/system.nix` |
| night light location | `[location]` in `noctalia/config.toml` |

On Ubuntu or Fedora, the app folders work as plain config. Link the ones you
want, such as `ln -s ~/nixos-config/helix ~/.config/helix`.

## How it is built

![How it fits together](docs/architecture.drawio.svg)

`flake.nix` pins every input in `flake.lock` and builds one system per folder
in `hosts/`. At boot, the login screen starts niri, which starts the Noctalia
shell, Welcome and Chinese input. The desktop colours follow the wallpaper.

| Path | What it holds |
|---|---|
| `flake.nix` | inputs and one system per host |
| `hosts/<host>/` | hardware, disk layout, snapshots, display settings |
| `modules/system.nix` | boot, users, login, desktop, sound, fingerprint, power |
| `modules/software.nix` | programs, containers, VMs, Flatpak, Syncthing, backups |
| `modules/chinese.nix` | Chinese input and fonts |
| `modules/home.nix` | links config folders into `~/.config`, scripts, wallpapers, theme |
| `git/` `helix/` `nushell/` `niri/` `wezterm/` `noctalia/` `vscodium/` | plain config files |
| `opencode/` | opencode config and skills, see `opencode/README.md` |
| `bin/` | `welcome`, `settings`, `apply` (Super+Shift+S), `backup-setup`, `checkout` |
| `docs/` | screenshots and diagrams. Open the `.drawio.svg` files in draw.io to edit |
