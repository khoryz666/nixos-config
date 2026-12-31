#!/usr/bin/env bash
# `backup-setup restore` with the real restic, on folders that stand in for the
# drive and the new laptop. Files that are there must win, and links of the old
# system must stay out.
set -euo pipefail
script=$(realpath "$(dirname "$0")/../bin/backup-setup.sh")
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export T=$t HOME=$t/old/home/me USER=me BACKUP_ROOT=$t/new PATH="$t/bin:$PATH" RESTIC_CACHE_DIR=$t/cache
fail() { echo "FAILED: $1" >&2; exit 1; }
fake() { cat > "$t/bin/$1"; chmod +x "$t/bin/$1"; }
mkdir -p "$t/bin" "$t"/new/{etc,dev/disk/by-label,mnt/backup} \
    "$HOME"/{Documents,.ssh,nixos-config,.local/state/nixos-config,.local/state/nix,.config}
fake sudo <<'SUDO'
#!/usr/bin/env bash
[ "$1" != install ] || { args=(); while [ $# -gt 0 ]; do [ "$1" = -o ] && { shift 2; continue; }; args+=("$1"); shift; done; set -- "${args[@]}"; }
exec "$@"
SUDO
fake systemctl <<< $'#!/usr/bin/env bash\necho "${STATE:-inactive}"'
fake nmcli <<< $'#!/usr/bin/env bash\nexit 0'
fake gum <<'GUM'
#!/usr/bin/env bash
if [ "$1" = confirm ]; then exit "${ANSWER:-0}"; fi
tee "$T/offered" | sed -n "${LINE:-1}s/.*\t//p"
GUM
run() { printf '%s\n' "${PASSWORD:-right}" | bash "$script" restore; }

echo old-key > "$HOME/.ssh/id"; echo first > "$HOME/Documents/a b.txt"; echo mine > "$HOME/.config/app"
echo old > "$HOME/nixos-config/flake.nix"; echo old > "$HOME/.local/state/nixos-config/applied"
ln -s /nix/store/gone "$HOME/.local/state/nix/profile"
echo right > "$t/pass"
drive=(restic -q -r "$t/new/mnt/backup/restic" --password-file "$t/pass")
if run > /dev/null 2>&1; then fail "went on without a drive"; fi
touch "$t/new/dev/disk/by-label/backup"
if run > /dev/null 2>&1; then fail "restored from an empty drive"; fi
"${drive[@]}" init; "${drive[@]}" backup "$HOME"
echo second > "$HOME/Documents/a b.txt"; "${drive[@]}" backup "$HOME"

# The new laptop has one file of its own already. Restic keeps full paths, so it is here.
new="$t/new$HOME"
mkdir -p "$new/.config"; echo new > "$new/.config/app"

if PASSWORD=wrong run > /dev/null 2>&1; then fail "a wrong password passed"; fi
[ ! -e "$t/new/etc/restic/password.new" ] || fail "a wrong password was kept"
if ANSWER=1 run > /dev/null 2>&1; then fail "went on without a yes"; fi
[ ! -e "$new/Documents" ] || fail "something came back without a yes"
if STATE=activating run > /dev/null 2>&1; then fail "restored during a backup"; fi

run > /dev/null
[ "$(wc -l < "$t/offered")" = 2 ] || fail "both copies should be offered"
[ "$(cat "$new/Documents/a b.txt")" = second ] || fail "the first line is not the newest copy"
[ "$(cat "$new/.ssh/id")" = old-key ] || fail "a hidden file did not come back"
[ "$(cat "$new/.config/app")" = new ] || fail "a file that was there was replaced"
[ ! -e "$new/nixos-config" ] || fail "nixos-config came back"
[ ! -e "$new/.local/state/nixos-config" ] || fail "the old laptop's state came back"
[ ! -L "$new/.local/state/nix/profile" ] || fail "a link into the old Nix store came back"
[ "$(cat "$t/new/etc/restic/password")" = right ] || fail "the password was not kept for the next backup"

rm -r "$new/Documents"
LINE=2 run < /dev/null > /dev/null
[ "$(cat "$new/Documents/a b.txt")" = first ] || fail "an older copy cannot be chosen"
echo "Bringing files back works, and leaves what is there."
