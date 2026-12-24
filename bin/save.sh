#!/usr/bin/env bash
# save: the one path a system change takes, from an edited file to a running
# system that every laptop can copy.
#
# INTENT
# - One pipeline. Win+S (panel), Win+Shift+S (terminal) and Updates all end up
#   here, so a fix to saving is made once. bin/apply.sh is only a terminal face.
# - No UI here. This prints JSON or writes progress to a file; the panels in
#   noctalia/plugins/desk only show it. Every command can be run by hand.
# - main never holds a config that does not build. Order: check for secrets,
#   commit, take in the other laptop's saves, build, push, switch. A failure
#   before the push undoes the commit and leaves the edits as they were.
# - Nothing the user wrote is destroyed. Discard is a stash. Going back is a new
#   save. A hard reset runs only where a clean tree was required first.
# - The laptop's name comes from its hardware, so a new ThinkPad needs no setup.
#
# DEBUG
#   save status | jq            what the panel sees
#   cat $XDG_RUNTIME_DIR/nixos-config/save.json   the step it is on
#   less $XDG_RUNTIME_DIR/nixos-config/save.log   full build output
set -Eeuo pipefail

repo="${NIXOS_CONFIG:-$HOME/nixos-config}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/nixos-config"
run="${XDG_RUNTIME_DIR:-/tmp}/nixos-config"
progress="$run/save.json"
log="$run/save.log"
host=$(cat /etc/hostname 2>/dev/null || uname -n)

mkdir -p "$state" "$run"
cd "$repo"

# ---------------------------------------------------------------- this laptop

# "ThinkPad T14 Gen 3" becomes t14-gen-3-1a2b. The last four characters come
# from a hash of the machine id, so two laptops of one model stay apart. Write
# another name into the file to rename this laptop.
machine() {
    local file="$state/machine" model slug tail
    if [ ! -s "$file" ]; then
        model=$(cat /sys/class/dmi/id/product_version 2>/dev/null || true)
        model=${model#ThinkPad }
        slug=$(printf '%s' "$model" | tr '[:upper:] ' '[:lower:]-' | tr -cd 'a-z0-9-')
        tail=$(sha256sum /etc/machine-id | cut -c1-4)
        echo "${slug:-$host}-$tail" > "$file"
    fi
    cat "$file"
}

# t14-gen-3-1a2b reads as "T14 Gen 3".
label() {
    printf '%s' "${1%-????}" | tr '-' ' ' \
        | awk '{ for (i = 1; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2); print }'
}

# ------------------------------------------------------------------- progress

name=""     # what this save is called
step=""     # secrets, fetch, build, send, switch
undo=""     # "", keep (put the edits back) or drop (the tree was clean before)
pending=0   # 1 when GitHub could not be reached
began=$(date +%s)

# write_progress <state> [extra json]. Written whole, then moved into place, so
# the panel never reads half a file.
write_progress() {
    local extra="${2:-}"
    [ -n "$extra" ] || extra='{}'
    jq -n --arg state "$1" --arg step "$step" --arg name "$name" \
        --argjson began "$began" --argjson pending "$pending" --argjson extra "$extra" \
        '{state: $state, step: $step, name: $name, began: $began, pending: ($pending == 1)} + $extra' \
        > "$progress.tmp"
    mv "$progress.tmp" "$progress"
}

at() {
    step=$1
    write_progress running
    echo "$2"
}

undo_commit() {
    case "$undo" in
        keep) git reset -q --soft HEAD^ && git reset -q ;;
        drop) git reset -q --hard HEAD^ ;;
    esac
    undo=""
}

# stop <state> <message> [extra json]
stop() {
    trap - ERR
    undo_commit
    write_progress "$1" "$(jq -n --arg error "$2" --argjson extra "${3:-null}" '{error: $error} + ($extra // {})')"
    echo "$2" >&2
    exit 1
}

# One save at a time, or two builds would fight over the same commit.
begin() {
    exec 9> "$run/lock"
    flock -n 9 || { echo "A save is already running." >&2; exit 1; }
    : > "$log"
    trap 'stop failed "Stopped at: $step. The full log says why."' ERR
    name=$1
    linked || stop failed "This laptop is not linked to GitHub yet. Connect to the internet and try again."
}

# ---------------------------------------------------------------------- steps

# A fresh install has files but no history until bin/checkout.sh links it. A
# commit before that would start a second history that can never be pushed.
linked() {
    [ -e .git/adopt ] || return 0
    checkout || true
    [ ! -e .git/adopt ]
}

require_clean() {
    [ -z "$(git status --porcelain)" ] || stop failed "Save or discard your changes first."
}

# The repo is public. Looks at added lines only, and names the file and line.
check_secrets() {
    local re hit
    re='-----BEGIN [A-Z ]*PRIVATE KEY-----|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|gho_[A-Za-z0-9]{30,}|sk-ant-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{40,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,}'
    hit=$(git diff --cached -U0 --no-color | awk '
        /^\+\+\+ / { file = substr($0, 7); next }
        /^@@ / { split($3, at, ","); line = substr(at[1], 2) - 1; next }
        /^\+/ { line++; print file "\t" line "\t" substr($0, 2) }' \
        | grep -E -m1 -- "$re" | cut -f1,2 || true)
    [ -n "$hit" ] || return 0
    git reset -q
    # The matching text stays out of the message: this file is world readable
    # to every program the user runs, and the panel shows it on screen.
    stop secret "This line looks like a key or token. Your repository is public, so it stays here." \
        "$(jq -n --arg file "${hit%%$'\t'*}" --argjson line "${hit##*$'\t'}" '{file: $file, line: $line}')"
}

commit() {
    git commit -q -m "$name" -m "Laptop: $(label "$(machine)")"
    undo=$1
}

# git settles only lines by itself. A file that one laptop deleted, or that is not
# text, still stops the rebase. The chosen side of such a file is taken whole.
settle() {
    local file stage=2 side=--ours # in a rebase, 2 is the other laptop and 3 this one
    [ "$prefer" = other ] || { stage=3 side=--theirs; }
    while [ -n "$(git diff --name-only --diff-filter=U)" ]; do
        while IFS= read -r -d '' file; do
            if git cat-file -e ":$stage:$file" 2> /dev/null; then
                { git checkout -q "$side" -- "$file" && git add -- "$file"; } || return 1
            else
                git rm -q -f -- "$file" || return 1
            fi
        done < <(git diff -z --name-only --diff-filter=U)
        GIT_EDITOR=true git rebase --continue >> "$log" 2>&1 || true
    done
    [ ! -d "$(git rev-parse --git-path rebase-merge)" ]
}

# Put this laptop's saves on top of the other's, so the push is a fast-forward
# and the build holds both. --prefer settles only what both laptops changed, and
# this laptop's version is first kept under refs/kept, because a side may be lost.
take_in() {
    local option=()
    at fetch "Taking in saves from your other laptops"
    if ! git fetch -q origin main '+refs/machines/*:refs/machines/*' 2>> "$log"; then
        pending=1 # offline: build what is here, the next save sends it
        return 0
    fi
    # In a rebase the commit being replayed is "theirs", so git's names are the
    # reverse of what a person means by mine and theirs.
    case "${prefer:-}" in
        mine) option=(-X theirs) ;;
        other) option=(-X ours) ;;
    esac
    local mine
    mine=$(git rev-parse HEAD)
    [ -z "${prefer:-}" ] || git update-ref "refs/kept/$(date +%Y%m%d-%H%M%S)" "$mine"
    if git rebase -q "${option[@]}" origin/main >> "$log" 2>&1 || { [ -n "${prefer:-}" ] && settle; }; then
        # The other side won everything, so there is no commit of ours to undo.
        [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ] || undo=""
        return 0
    fi

    local file files sides stages
    file=$(git diff --name-only --diff-filter=U | head -n1)
    sides=$(awk '
        /^<<<<<<< / { side = "other"; next }
        /^\|\|\|\|\|\|\| / { side = ""; next }
        /^=======$/ { side = "mine"; next }
        /^>>>>>>> / { exit }
        side { print side "\t" $0 }' "$file" 2>/dev/null || true)
    # A file missing on one side has no marked lines to show.
    stages=$(git ls-files -u -- "$file" | awk '{ print $3 }')
    grep -q 2 <<< "$stages" || sides=$'mine\tChanged the file'
    grep -q 3 <<< "$stages" || sides=$'other\tChanged the file'
    # The rebase stops at the first save that clashes. The choice counts for all.
    files=$({ git diff --name-only --diff-filter=U
        git merge-tree --write-tree --name-only --no-messages "$mine" origin/main | tail -n +2 || true; } | sort -u)
    git rebase --abort
    stop conflict "You changed the same line on two laptops." "$(
        jq -n --arg file "$file" --arg files "$files" --arg sides "$sides" '
            ($sides | split("\n") | map(select(length > 0) | split("\t"))) as $rows
            | def side($s): [$rows[] | select(.[0] == $s) | .[1:] | join("\t") | gsub("^\\s+|\\s+$"; "")];
            {file: $file, files: ($files | split("\n")), mine: side("mine"), other: side("other")}')"
}

# Nix prints a long trace. The last "error:" is the cause and the last position
# inside this repo is where to look.
build_error() {
    local message where file="" line=0
    message=$(grep -E '^[[:space:]]*error:[[:space:]]*[^[:space:]]' "$log" | tail -n1 | sed -E 's/^[[:space:]]*error:[[:space:]]*//' || true)
    while IFS= read -r where; do
        [ -e "${where%%:*}" ] || continue
        file=${where%%:*}
        line=${where##*:}
    done < <(grep -oE '(-source|»)/[^: ]+:[0-9]+:' "$log" | sed -E 's/^(-source|»)\///; s/:$//')
    case "$message" in
        "undefined variable '"*)
            message=${message#undefined variable \'}
            message="There is no program or name called ${message%\'*}."
            ;;
        "") message="The build failed. The full log says why." ;;
    esac
    jq -n --arg error "$message" --arg file "$file" --argjson line "$line" \
        '{error: $error} + (if $file == "" then {} else {file: $file, line: $line} end)'
}

built=""
build() {
    at build "Building"
    # Watched in a terminal, the build prints as it goes. From a panel it only
    # fills the log.
    local out=/dev/null detail
    [ ! -t 2 ] || out=/dev/stderr
    if ! built=$(nix build --no-link --print-out-paths --print-build-logs \
        "$repo#nixosConfigurations.$host.config.system.build.toplevel" 2> >(tee -a "$log" > "$out")); then
        sleep 0.2 # let tee write the last lines
        detail=$(build_error)
        stop failed "$(jq -r .error <<< "$detail")" "$detail"
    fi
}

send() {
    at send "Sending to GitHub"
    undo="" # it builds, so it is kept from here on, sent or not
    [ "$pending" = 0 ] || return 0
    git push -q origin HEAD:main 2>> "$log" || pending=1
}

# Root is asked for once, at the end, for one small script that accepts only a
# built system. In a terminal sudo asks; from a panel the desktop's own dialog
# does, which takes a fingerprint.
become_root() {
    local tool
    tool=$(command -v system-switch)
    if [ -t 0 ]; then sudo "$tool" "$@"; else pkexec "$tool" "$@"; fi
}

switch_over() {
    at switch "Switching this laptop"
    local code=0 kept="Your save is kept." off="Saved, not running" broken="Saved, with a problem"
    [ "$1" = switch ] || { kept="Your changes are still here." off="Not running" broken="Running, with a problem"; }
    become_root "$1" "$built" >> "$log" 2>&1 || code=$?
    case "$code" in
        0 | 4) ;;
        126 | 127) stop failed "Not approved, so this laptop still runs the last system. $kept" "$(titled "$off")" ;;
        # switch-to-configuration: 4 is "running, but some units failed". Lower
        # codes stop before anything changes, such as a boot entry not written.
        *) stop failed "Could not switch, so this laptop still runs the last system. $kept The full log says why." "$(titled "$off")" ;;
    esac
    [ "$1" != switch ] || record
    [ "$code" = 0 ] || stop failed "The new system is running, but a service did not start. The full log names it." "$(titled "$broken")"
}

# The heading for a failure. Without one the panel says "Not saved".
titled() { jq -n --arg title "$1" '{title: $title}'; }

record() {
    git rev-parse HEAD > "$state/applied"
    # A ref for each laptop records which save it runs. History reads them. They
    # are not commits, so they never clutter main or cause a conflict.
    git update-ref "refs/machines/$(machine)" HEAD
    [ "$pending" = 1 ] || git push -q -f origin "HEAD:refs/machines/$(machine)" 2>> "$log" || true
}

finish() {
    step="done"
    write_progress "done"
    if [ "$pending" = 1 ]; then
        echo "Saved on this laptop. It goes to GitHub when you are online."
    else
        echo "Saved."
    fi
}

deliver() {
    take_in
    build
    send
    switch_over switch
    finish
}

# ------------------------------------------------------------------- commands

# Plain names for the folders, so a change reads as "Terminal", not as a path.
area() {
    case "$1" in
        flake.lock) echo Versions ;;
        modules/software.nix) echo Programs ;;
        modules/chinese.nix) echo "Chinese input" ;;
        modules/* | flake.nix) echo System ;;
        hosts/*) echo Laptop ;;
        helix/*) echo Editor ;;
        ghostty/*) echo Terminal ;;
        nushell/*) echo Shell ;;
        niri/*) echo "Keys and windows" ;;
        noctalia/*) echo Desktop ;;
        luciole/*) echo Files ;;
        git/*) echo Git ;;
        zed/*) echo Zed ;;
        opencode/*) echo "AI tools" ;;
        quickemu/*) echo "Virtual machines" ;;
        site/*) echo Website ;;
        bin/*) echo Scripts ;;
        docs/* | README.md) echo Notes ;;
        *) echo Other ;;
    esac
}

# One changed file as {file, area, was, now, more}. Only a few lines are kept:
# the panel is for recognising a change, `git diff` is for reading it.
file_json() {
    local file=$1 text
    if git cat-file -e "HEAD:$file" 2>/dev/null; then
        text=$(git diff HEAD -U0 --no-color -- "$file" | grep -aE '^[+-]' | grep -avE '^(\+\+\+|---) ' || true)
    else
        text=$(head -c 20000 -- "$file" 2>/dev/null | tr -d '\0' | sed 's/^/+/' || true)
    fi
    jq -n --arg file "$file" --arg area "$(area "$file")" --rawfile text <(printf '%s' "$text" | head -c 60000) '
        def side($c): [$text | split("\n")[] | select(startswith($c)) | .[1:] | gsub("^\\s+|\\s+$"; "") | select(. != "") | .[0:90]];
        side("-") as $was | side("+") as $now
        | {file: $file, area: $area, was: $was[0:3], now: $now[0:3], more: ([$was, $now | length - 3 | select(. > 0)] | add // 0)}'
}

# A name to start from: "Add blender" for a new program, else the areas touched.
suggest() {
    jq -r '
        [.[].area] | unique as $areas
        | if $areas == ["Programs"] then "PROGRAMS"
          elif $areas == ["Versions"] then "Update"
          else "Change " + ($areas | map(ascii_downcase) | join(", ")) end'
}

cmd_status() {
    if [ -e .git/adopt ] || ! git rev-parse -q --verify HEAD > /dev/null; then
        echo '{"linked": false, "files": [], "ahead": 0, "behind": [], "applied": true}'
        return
    fi
    local files="[]" entry list=() days ahead behind applied=true other=false aside=false title added
    while IFS= read -r -d '' entry; do list+=("${entry:3}"); done \
        < <(git status --porcelain -z --untracked-files=all --no-renames)
    if [ "${#list[@]}" -gt 0 ]; then
        files=$(for entry in "${list[@]:0:40}"; do file_json "$entry"; done | jq -s .)
    fi
    title=$(suggest <<< "$files")
    if [ "$title" = PROGRAMS ]; then
        added=$(jq -r '[.[].now[] | select(test("^[A-Za-z0-9_. -]+$"))] | join(", ")' <<< "$files")
        title="Change programs"
        [ -z "$added" ] || title="Add $added"
    fi
    ahead=$(git rev-list --count origin/main..HEAD 2>/dev/null || echo 0)
    behind=$(git log --format=%s HEAD..origin/main 2>/dev/null | jq -R . | jq -s .)
    days=$(( ($(date +%s) - $(jq '.nodes.nixpkgs.locked.lastModified' flake.lock)) / 86400 ))
    if [ -s "$state/applied" ] && [ "$(cat "$state/applied")" != "$(git rev-parse HEAD)" ]; then applied=false; fi
    [[ "$(git stash list -n 1 --format=%gs)" != *": Discarded "* ]] || aside=true
    # An older system picked in the boot menu, or a try. A restart ends either.
    [ "$(readlink -f /run/current-system)" = "$(readlink -f /nix/var/nix/profiles/system)" ] || other=true
    jq -n --argjson files "$files" --argjson count "${#list[@]}" --argjson ahead "$ahead" \
        --argjson behind "$behind" --argjson days "$days" --argjson applied "$applied" --argjson other "$other" --argjson aside "$aside" \
        --arg title "$title" --arg me "$(label "$(machine)")" \
        '{linked: true, files: $files, count: $count, title: $title, ahead: $ahead, behind: $behind, days: $days, applied: $applied, other: $other, aside: $aside, me: $me}'
}

# Only learns what is new on GitHub. Never touches files.
cmd_fetch() {
    [ -e .git/adopt ] || git fetch -q origin main '+refs/machines/*:refs/machines/*'
}

cmd_run() {
    local title="" prefer=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --name) title=$2; shift 2 ;;
            --prefer) prefer=$2; shift 2 ;;
            *) echo "unknown option: $1" >&2; exit 2 ;;
        esac
    done
    begin "${title:-Save from $(label "$(machine)")}"
    at secrets "Checking for keys and tokens"
    # No edits is fine: this then takes in the other laptop's saves, or retries
    # one that was not sent or not switched to.
    if [ -n "$(git status --porcelain)" ]; then
        git add -A
        check_secrets
        commit keep
    fi
    deliver
}

# Runs the edits without saving them. A reboot brings the old system back.
cmd_try() {
    begin "Try until restart"
    git add -A -N # a flake sees only files git knows about
    build
    switch_over test
    step="done"
    write_progress tried
    echo "Running until you restart. Not saved."
}

cmd_update() {
    begin "Update"
    require_clean
    at fetch "Getting new versions"
    nix flake update >> "$log" 2>&1 || {
        git checkout -q -- flake.lock
        stop failed "Could not get new versions. Check your connection."
    }
    if [ -n "$(git status --porcelain)" ]; then
        git add flake.lock
        commit drop # a failed update puts the old versions back
    fi
    deliver
    flatpak update --noninteractive -y >> "$log" 2>&1 || true
}

# Go back by making a new save whose files equal the old one's. History only
# grows, so the other laptop can follow and this can itself be undone.
cmd_back() {
    local rev
    rev=$(git rev-parse --verify "$1^{commit}")
    begin "Go back to: $(git log -1 --format=%s "$rev")"
    require_clean
    git read-tree -u --reset "$rev"
    git diff --cached --quiet || commit drop
    deliver
}

cmd_discard() {
    git add -A # `try` leaves new files half added, and stash refuses those
    git stash push -q -m "Discarded $(date +%F\ %T)"
}
cmd_undiscard() { git stash pop -q; }

cmd_history() {
    local machines
    machines=$(git for-each-ref refs/machines --format='%(objectname) %(refname:lstrip=2)' \
        | while read -r rev id; do
            jq -n --arg rev "$rev" --arg id "$id" --arg label "$(label "$id")" \
                --argjson behind "$(git rev-list --count "$rev..HEAD" 2>/dev/null || echo 0)" \
                '{rev: $rev, id: $id, label: $label, behind: $behind}'
        done | jq -s .)
    git log -n 60 --date=format-local:'%m-%d %H:%M' --format='%H%x1f%cd%x1f%s' HEAD \
        | jq -R --argjson machines "$machines" 'split("\u001f") as [$rev, $when, $name]
            | {rev: $rev, when: $when, name: $name, laptops: [$machines[] | select(.rev == $rev)]}' \
        | jq -s --argjson machines "$machines" --arg me "$(machine)" '{saves: ., machines: $machines, me: $me}'
}

case "${1:-}" in
    status) cmd_status ;;
    fetch) cmd_fetch ;;
    run) shift; cmd_run "$@" ;;
    try) cmd_try ;;
    update) cmd_update ;;
    back) cmd_back "${2:?which save?}" ;;
    discard) cmd_discard ;;
    undiscard) cmd_undiscard ;;
    history) cmd_history ;;
    # -+F: git's pager closes at once when the text fits on one screen.
    show) GIT_PAGER='less -+F' git show --stat --patch "${2:?which save?}" ;;
    log) less "$log" ;;
    machine) machine ;;
    *)
        echo "save status | run [--name TEXT] [--prefer mine|other] | try | update | back REV" >&2
        echo "     discard | undiscard | history | show REV | fetch | log | machine" >&2
        exit 2
        ;;
esac
