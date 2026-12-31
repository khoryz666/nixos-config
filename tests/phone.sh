#!/usr/bin/env bash
# bin/phone.sh against folders that stand in for the phone and two drives.
# Moving deletes files, so what must stay on the phone is checked too.
set -euo pipefail
script=$(realpath "$(dirname "$0")/../bin/phone.sh")
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export T=$t HOME=$t/home XDG_RUNTIME_DIR=$t/run PATH="$t/bin:$PATH"
phone="$t/run/gvfs/mtp:host=Test_Phone/Internal shared storage"
mkdir -p "$t"/{bin,home,disk} "$phone"/{DCIM/Camera,Download,Android/data/app,Android/media/com.chat/Chat/Media/Images/Sent}

fake() { cat > "$t/bin/$1"; chmod +x "$t/bin/$1"; }
fake gio <<< $'#!/usr/bin/env bash\necho "  activation_root=mtp://Test_Phone/"'
fake sleep <<< $'#!/usr/bin/env bash\nexit 0'
fake notify-send <<< $'#!/usr/bin/env bash\nexit 0'
fake udisksctl <<< $'#!/usr/bin/env bash\nexit 0'
fake lsblk <<'LSBLK'
#!/usr/bin/env bash
case "$*" in
*MOUNTPOINT*/dev/b) echo "$T/disk" ;;
*) echo '{"blockdevices": [
    {"name": "/dev/in", "uuid": "IN", "label": "root", "size": "1T", "fstype": "ext4", "tran": "nvme"},
    {"name": "/dev/l", "uuid": "L", "label": "backup", "size": "1T", "fstype": "ext4", "tran": "usb"},
    {"name": "/dev/a", "uuid": "A", "label": "phone", "size": "64G", "fstype": "exfat", "tran": "usb"},
    {"name": "/dev/disk", "uuid": null, "label": null, "size": "2T", "fstype": null, "tran": "usb", "children": [
        {"name": "/dev/b", "uuid": "B", "label": "Big, disk", "size": "2T", "fstype": "ntfs", "tran": null}]}]}' ;;
esac
LSBLK
# Picks the first line that holds $PICK. Records what was offered.
fake gum <<'GUM'
#!/usr/bin/env bash
if [ "$1" = confirm ]; then exit "${ANSWER:-0}"; fi
tee -a "$T/offered" | grep -F -- "$PICK" | head -n1 | cut -f2
GUM
fail() { echo "FAILED: $1" >&2; exit 1; }
have() { [ -f "$1" ] || fail "missing $1"; }
gone() { [ ! -e "$1" ] || fail "should not exist: $1"; }

echo photo > "$phone/DCIM/Camera/it's a [1] photo.jpg"
echo loose > "$phone/Download/loose.pdf"
echo secret > "$phone/Android/data/app/cache"
echo sent > "$phone/Android/media/com.chat/Chat/Media/Images/Sent/a.jpg"

[ "$(bash "$script" path)" = "$t/run/gvfs/mtp:host=Test_Phone" ] || fail "did not find the phone"
mv "$t/run/gvfs" "$t/run/away"
if PHONE_TRIES=1 bash "$script" path > /dev/null 2>&1; then fail "found a phone that is not there"; fi
mv "$t/run/away" "$t/run/gvfs"

# "Move" picks the drive, then the folder: both hold the text in PICK.
echo other > "$phone/Download/disk.pdf"
if ANSWER=1 PICK=disk bash "$script" move > /dev/null 2>&1; then fail "moved without a yes"; fi
have "$phone/Download/disk.pdf"
mkdir "$phone/DCIM/disk"; echo a > "$phone/DCIM/disk/a.jpg"
: > "$t/offered"
PICK=disk bash "$script" move > /dev/null
! grep -qE 'root|backup|phone' "$t/offered" || fail "offered a drive with another job"
grep -q 'Chat/Media/Images' "$t/offered" || fail "chat media is not offered"
gone "$phone/DCIM/disk/a.jpg"; have "$phone/DCIM/Camera/it's a [1] photo.jpg"; have "$phone/Download/disk.pdf"
[ "$(cat "$t"/disk/Phone\ files/*/Internal\ shared\ storage/DCIM/disk/a.jpg)" = a ] || fail "the moved file is wrong"

# A phone without chat apps works too.
rm -r "$phone/Android/media"; echo c > "$phone/DCIM/disk/c.jpg"
PICK=disk bash "$script" move > /dev/null; gone "$phone/DCIM/disk/c.jpg"

# Files are checked and deleted ten at a time. None may be missed.
for n in $(seq 25); do echo "$n" > "$phone/DCIM/disk/n $n.jpg"; done
PICK=disk bash "$script" move > "$t/out" 2>&1
[ -z "$(ls "$phone/DCIM/disk")" ] || fail "files were left on the phone"
[ "$(cat "$t"/disk/Phone\ files/*/Internal\ shared\ storage/DCIM/disk/n\ *.jpg | sort -n | tr '\n' ' ')" = "$(seq -s ' ' 25) " ] || fail "a moved file is wrong"
grep -q '20 of 25' "$t/out" || fail "the bar does not move"

# A copy that fails must delete nothing.
echo b > "$phone/DCIM/disk/b.jpg"
fake rsync <<< $'#!/usr/bin/env bash\nexit 23'
if PICK=disk bash "$script" move > /dev/null 2>&1; then fail "a failed copy passed"; fi
have "$phone/DCIM/disk/b.jpg"
# Setup fetches the lists once, then brings them up to date. Offline it uses what is there.
fake git <<'GIT'
#!/usr/bin/env bash
echo "$*" >> "$T/git"
[ -z "${OFFLINE:-}" ] || exit 128
[ "$1" = clone ] || exit 0
mkdir -p "$3"
printf '#!/usr/bin/env bash\necho "$*" >> "$T/setup"\n' > "$3/phone.sh"
chmod +x "$3/phone.sh"
GIT
if OFFLINE=1 bash "$script" setup > /dev/null 2>&1; then fail "setup passed without its lists"; fi
gone "$t/setup"
bash "$script" setup
! grep -q pull "$t/git" || fail "setup updated lists it had just fetched"
bash "$script" setup
grep -q "pull -q --ff-only" "$t/git" || fail "setup did not update the lists"
OFFLINE=1 bash "$script" setup > /dev/null
[ "$(cat "$t/setup")" = $'apply\napply\napply' ] || fail "setup did not start"
[ "$(grep -c ^clone "$t/git")" = 2 ] || fail "setup fetched lists that were there" # one offline, one real

# Over Wi-Fi. The fake KDE Connect knows one paired phone in reach, unless GONE.
fake kdeconnect-cli <<'KDE'
#!/usr/bin/env bash
echo "$*" >> "$T/kde"
case "$*" in
*--list-available*) [ -n "${GONE:-}" ] || echo "abc123 My Pixel 9" ;;
*--list-devices*) printf 'abc123 My Pixel 9\nnew456 Other phone\n' ;;
*--get-mount-point*) echo "$T/mounted" ;;
*--pair) touch "$T/paired" ;;
esac
KDE
fake busctl <<'BUS'
#!/usr/bin/env bash
case "$*" in
*abc123/battery*) echo "i ${CHARGE:-82}" ;;
*abc123*isPaired*) echo "b true" ;;
*new456*isPaired*) if [ -e "$T/paired" ]; then echo "b true"; else echo "b false"; fi ;;
*isReachable*) echo "b true" ;;
*verificationKey*) echo 's "AB12CD34"' ;;
*) exit 1 ;;
esac
BUS
[ "$(bash "$script" list | jq -c .)" = '{"phones":[{"id":"abc123","name":"My Pixel 9","charge":82}]}' ] || fail "the list is wrong"
[ "$(CHARGE=-1 bash "$script" list | jq -c '.phones[0].charge')" = null ] || fail "an unknown charge was shown"
[ "$(GONE=1 bash "$script" list | jq -c .)" = '{"phones":[]}' ] || fail "a phone out of reach is listed"
bash "$script" ring; grep -qF -- "--device abc123 --ring" "$t/kde" || fail "did not ring"
: > "$t/kde"
if GONE=1 bash "$script" ring 2> /dev/null; then fail "rang a phone that is not there"; fi
! grep -q ring "$t/kde" || fail "asked for a ring without a phone"
mkdir -p "$t/home/Downloads"; echo x > "$t/home/Downloads/it's 1.pdf"
fake gum <<< $'#!/usr/bin/env bash\nif [ "$1" = confirm ]; then exit "${ANSWER:-0}"; fi\nhead -n1 | sed "s/.*\t//"'
bash "$script" send
grep -qF -- "--share $t/home/Downloads/it's 1.pdf" "$t/kde" || fail "did not send the newest file"
bash "$script" pair > "$t/out"
grep -q 'AB12CD34' "$t/out" || fail "the key to compare is not shown"
grep -qF -- "--device new456 --pair" "$t/kde" || fail "did not ask the new phone"
grep -q '^Paired' "$t/out" || fail "did not see that it paired"
if bash "$script" files 2> /dev/null; then fail "opened files that are not mounted"; fi
echo "Finding a phone, moving files off it, starting its setup and using it over Wi-Fi work."
