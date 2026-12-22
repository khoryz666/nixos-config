# Desk: what it is for, and how to fix it without breaking that

Desk is our own Noctalia plugin plus the commands behind it. It is Setup,
Settings, Save, History, Updates, Keys, Bluetooth, Backups, the save state in the
top bar and the key line at the bottom.

Read the first two sections before changing anything. Each file also opens with an
INTENT block. When a fix and an INTENT disagree, stop and decide which one is
wrong. If it is the intent, change its text in the same commit.

## Who it is for

Someone who can press Tab and Enter, knows a little Helix, and wants a system they
can shape and copy to any ThinkPad. They use the keyboard for everything and the
mouse in the browser.

## Rules

1. **One lit thing.** One item on a panel is filled with the focus colour, and
   Enter acts on it. The focus colour is never decoration.
2. **Tab and Enter are enough.** Every control is reached with Tab. Arrows and
   Del are shortcuts. Esc always closes and never loses anything.
3. **The key line stays.** Same place, same height, always shown, at most seven
   keys. It has no off switch.
4. **The bar is quiet.** Something is added there only if the user must know it
   without asking.
5. **Colours have one meaning.** Focus is where the keyboard is. Amber is waiting.
   Green is safe. Red is stopped or erased. A word always stands beside a colour.
6. **Plain, short words.** No commit, flake or rebuild on screen. Keys are words,
   not arrows. No decorative signs.
7. **A button says what happens.** "Save 2 changes first", never a grey button.
8. **Luau draws, bash works.** A panel holds no logic about Git, Nix or devices. A
   command in `bin/` prints no layout.
9. **main always builds.** Nothing is pushed before it has built here.
10. **Nothing written is lost.** Discard can be undone, going back is a new save,
    and restoring keeps the present file.
11. **A new laptop needs no edit.** If a feature needs a line per laptop, find
    another way.

## Where things are

| On screen | Drawn by `noctalia/plugins/desk/` | Work done by |
|---|---|---|
| Key line | `hints.luau` | niri events, read in `service.luau` |
| Save state in the bar | `status.luau` | `save status` |
| Setup | `setup.luau` | `welcome` |
| Settings, Win+X | `settings.luau`, `lib/settings.luau` | `settings` |
| Save, Win+S | `save.luau` | `save run`, `save try` |
| History | `history.luau` | `save history`, `save back` |
| Updates | `updates.luau` | `save update` |
| Keys, Win+/ | `keys.luau` | reads `niri/config.kdl` |
| Bluetooth, Win+B | `bluetooth.luau` | `bt` |
| Backups | `backups.luau` | `restore` |
| Extra results in Win+D | `open.luau` | `settings`, `bt`, `add-program` |

Shared: `lib/kit.luau` (rows, buttons, fields, focus, colours), `lib/run.luau`
(calls a command), `service.luau` (watches, and tells the others through state).

## Find the broken half

Run the command by hand first. If its answer is right, the fault is in the Luau.

```sh
save status | jq
settings values | jq
bt list | jq
welcome status | jq
restore list ~/Documents/some-file | jq
add-program search blender | jq
```

| What you see | Look at |
|---|---|
| no panel opens, no key line | Noctalia's log. A mistake in `plugin.toml` stops the whole plugin |
| one panel is empty | the log again. It names the `.luau` file and the line |
| a panel shows old values | `save status`, then whether `service.luau` is running |
| a key does nothing in a panel | `capture_keys` in `plugin.toml`, then `Kit:key` in `lib/kit.luau` |
| the wrong keys in the key line | `niri msg windows` for the app id, then `APPS` in `hints.luau` |
| a save stops | `save log`, and `$XDG_RUNTIME_DIR/nixos-config/save.json` for the step |
| no approval dialog | `polkit_agent = true` in `noctalia/config.toml` |

To see Noctalia's log, quit it with `pkill noctalia` and start `noctalia` in a
terminal. Saving a `.luau` file reloads it. `plugin.toml` is read again when
`noctalia/config.toml` changes.

**If every panel is broken**, Win+T opens a terminal and Win+Shift+S saves from
there. Neither needs Desk. The boot menu has the previous system.

## Common changes

- **A setting**: a row in `lib/settings.luau` and a case with the same id in
  `bin/settings.sh`. It is then in Settings and in Open.
- **Keys for an app**: a row in `APPS` in `hints.luau`.
- **A key**: one line in `niri/config.kdl` with a `hotkey-overlay-title`. It is
  then found in Keys. Put it in `ESSENTIAL` only if a beginner needs it.
- **A step in Setup**: think twice. Setup asks for what a laptop cannot do
  without. Anything else is a row on its last screen.

## Tested, and not

Checked where this was written: the flake builds, the scripts pass shellcheck,
and `save` was run between two pretend laptops (new save, build error, key in a
file, conflict, going back, offline, history).

Checked in virtual machines (QEMU, Noctalia 5.7.0, niri on a virgl GPU):

- `bin/install.sh` on an empty UEFI NVMe disk: the form, the passphrase twice,
  encryption, install, and the graphical passphrase screen at the next boot
- login, Setup's password step (the new password works, the old one does not),
  its GitHub code, the five-key lesson with real key presses, and Ready
- Save, Settings, Keys, Bluetooth (no adapter), Open with settings and `add`,
  Notices, History, Updates and Backups, each drawn and taking keys
- the approval dialog for the root half of a save, approved and refused
- Setup's Wi-Fi step on a virtual Wi-Fi network: a wrong password says so and
  Setup stays, the right one joins and is remembered
- a whole save from the Save panel: build, approval, switch, and "saved on this
  laptop" when GitHub could not be reached

Not yet seen on a real laptop. Look here first:

- `bt pair` with a keyboard that shows a code. It reads bluetoothctl's own words
- GitHub sign-in finished in the browser
- fingerprint steps, and how text fits at the laptop's own scale
- the first package index, which can take minutes and a few GB of memory

Known gaps against the wireframes: the login and lock screens keep Noctalia's own
layout, the clipboard and power menus are Noctalia's with fewer parts, and spaces
have numbers but no names. In a text field Left, Right and Del do nothing,
because the panel captures them; Backspace edits.
