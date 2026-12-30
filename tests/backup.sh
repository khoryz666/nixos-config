#!/usr/bin/env bash
# The bar in bin/backup-setup.sh, against lines restic 0.20 wrote. It reads text
# meant for people, so an update of restic can change it.
set -euo pipefail
eval "$(sed -n '/^bar() {/,/^}/p' "$(dirname "$0")/../bin/backup-setup.sh")"

# shows <what> <line>...: what the bar says after the last line.
shows() {
    local want=$1 got
    shift
    got=$(printf '%s\n' "$@" | bar | tr '\r' '\n' | tail -n2 | head -n1 | sed 's/^\x1b\[K//; s/  [0-9]*:[0-9]*  /  /')
    [ "$got" = "$want" ] || { printf 'got  %s\nwant %s\n' "$got" "$want"; exit 1; }
}
looking='[0:02] 59270 files 839.293 MiB, total 69369 files 2.066 GiB, 0 errors'
copying='[0:04] 50.42%  94973 files 6.902 GiB, total 137232 files 44.542 GiB, 0 errors ETA 1:02'
last='[0:06] 137232 files 44.542 GiB, total 137232 files 44.542 GiB, 0 errors'
empty='[                              ]   0%' half='[###############               ]  50%' full='[##############################] 100%'
shows "$empty  Looking for changes" 'using parent snapshot 8bc99684' "$looking"
shows "$half  Copying, 1:02 left" "$looking" "$copying" '/home/me/100.00% of it'
shows "$full  Writing the last files" "$copying" "$last"
shows "$full  Copied. Removing old backups" "$last" 'snapshot b710ddb8 saved' '[0:01] 12.00%  1 / 12 packs repacked'

# With nothing new to read it still moves.
got=$( (sleep 2.5) | bar | tr -cd '\r' | wc -c)
[ "$got" -ge 3 ] || { echo "the bar stands still"; exit 1; }
echo "The backup shows how far it is."
