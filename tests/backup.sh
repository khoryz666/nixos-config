#!/usr/bin/env bash
# The bar in bin/backup-setup.sh, against lines restic 0.20 wrote. It reads text
# meant for people, so an update of restic can change it.
set -euo pipefail
eval "$(sed -n '/^bar() {/,/^}/p' "$(dirname "$0")/../bin/backup-setup.sh")"

got=$(bar << 'TEXT'
using parent snapshot 8bc99684
[0:00] 300 files 62.662 MiB, 0 errors
[0:05] 50.42%  300 files 651.314 MiB, total 301 files 1.465 GiB, 0 errors ETA 1:02
/home/me/100.00% of it
[0:00] 100.00%  217 / 217 packs processed
TEXT
)
want=$(printf '\r\033[K[%-30s] 50%%, 1:02 left' '###############')
[ "$got" = "$want" ] || { printf 'got  %q\nwant %q\n' "$got" "$want"; exit 1; }
echo "The backup shows how far it is."
