#!/usr/bin/env bash
# save: the one path a system change takes, from an edited file to a running
# system that GitHub holds a copy of.
#
# INTENT
# - One pipeline. Win+S (panel), Win+Shift+S (terminal), Updates and the weekly
#   update all end up here, so a fix to saving is made once. bin/apply.sh is only a terminal face.
# - No UI here. This prints JSON or writes progress to a file; the panels in
#   noctalia/plugins/desk only show it. Every command can be run by hand.
# - main never holds a config that does not build. Order: commit, check
#   for secrets, take in edits made on GitHub, build, push, switch. A failure or a
#   closed window before the push undoes the commit and leaves the edits as they
#   were.
# - Nothing the user wrote is destroyed. Discard is a stash. Going back is a new
#   save. No hard reset: files may be edited while a build runs.
# - One laptop. GitHub is its copy, not a meeting point, so there is no choosing
#   between versions here. The rare clash is settled with git, see README.md.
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

# ------------------------------------------------------------------- progress

name=""     # what this save is called
step=""     # secrets, fetch, build, send, switch
undo=""     # "", keep (put the edits back), drop (the tree was clean before) or
            # lock (new versions fetched, but not committed yet)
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
    # Shows it at once. If this fails, the desk service still looks every two seconds.
    timeout 1 noctalia msg plugin hongye/desk:service all progress > /dev/null 2>&1 || true
}

steps=(secrets fetch build send switch) # in the order they run
at() {
    local i
    step=$1
    write_progress running
    for i in "${!steps[@]}"; do
        [ "${steps[i]}" != "$step" ] || echo "Step $((i + 1)) of ${#steps[@]}: $2"
    done
}

undo_commit() {
    case "$undo" in
        keep) git reset -q --soft HEAD^ && git reset -q ;;
        # What was edited during the build stays. If both changed one file, so do the
        # changes of the commit, because then git cannot take back only its own.
        drop) git reset -q --keep HEAD^ 2>> "$log" || { git reset -q --soft HEAD^ && git reset -q; } ;;
        lock) git checkout -q -- flake.lock ;;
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

# A closed terminal or Ctrl+C. Without this the panel would say "Saving" for good.
interrupted() {
    trap '' HUP INT TERM
    [ ! -d "$(git rev-parse --git-path rebase-merge)" ] || git rebase --abort
    stop failed "The save was interrupted."
}

# One save at a time, or two builds would fight over the same commit.
begin() {
    exec 9> "$run/lock"
    flock -n 9 || { echo "A save is already running." >&2; exit 1; }
    : > "$log"
    # Not in a subshell: its failure reaches this shell too, and would undo twice.
    trap '[ "$BASH_SUBSHELL" != 0 ] || stop failed "Stopped at: $step. The full log says why."' ERR
    trap interrupted HUP INT TERM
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

# The repo is public. gitleaks knows what keys look like. A false alarm is let
# through with the comment gitleaks:allow at the end of that line. It reads every
# commit that GitHub does not have, because not all of them were made here.
check_secrets() {
    local hit what="This line looks like a key or token. Your repository is public, so it stays here."
    at secrets "Checking for keys and tokens"
    hit=$(gitleaks git --log-opts=origin/main..HEAD --redact --no-banner --exit-code 0 --report-format json --report-path - . 2>> "$log" \
        | jq -c 'first(.[]) // empty | {file: .File, line: .StartLine, commit: .Commit}')
    [ -n "$hit" ] || return 0
    # Only the commit of this save is undone. In an older one the line has to be
    # taken out by hand, or it would be sent as part of the history.
    if [ "$undo" != keep ] || [ "$(jq -r .commit <<< "$hit")" != "$(git rev-parse HEAD)" ]; then
        what="The commit $(jq -r '.commit[:7]' <<< "$hit") was never sent and holds what looks like a key or token. Take it out with git rebase -i origin/main, then save again."
    fi
    # The matching text stays out of the message: this file is world readable
    # to every program the user runs, and the panel shows it on screen.
    stop secret "$what" "$hit"
}

commit() {
    git commit -q -m "$name"
    undo=$1
}

# Edits made on GitHub itself go under this save, so the push is a fast-forward
# and the build holds both.
take_in() {
    local before files
    check_secrets # here, because everything that is sent comes past
    at fetch "Getting what is new"
    if ! git fetch -q origin main 2>> "$log"; then
        pending=1 # offline: build what is here, the next save sends it
        return 0
    fi
    before=$(git log -1 --format='%at %s')
    if git rebase -q origin/main >> "$log" 2>&1; then
        # Git leaves out a save that GitHub already holds. Then none is to be undone.
        [ "$(git log -1 --format='%at %s')" = "$before" ] || undo=""
        return 0
    fi
    files=$(git diff --name-only --diff-filter=U | paste -sd ' ')
    git rebase --abort
    stop failed "GitHub has another change to the same lines, in $files. README.md says how to join them."
}

# Nix prints a long trace. The last "error:" is the cause and the last position
# inside this repo is where to look.
build_error() {
    local message where file="" line=0
    # From the check in modules/system.nix, for files that Nix itself does not read.
    where=$(sed -n 's/^desktop-config> broken: //p' "$log" | tail -n1)
    if [ -n "$where" ]; then
        jq -n --arg where "$where" '
            ($where | capture("^(?<file>[^:]+):(?<line>[0-9]+): (?<error>.*)$") | .line |= tonumber)
            // {error: $where}'
        return
    fi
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
    # Without SHELL: pkexec refuses, before it asks, when it is not in /etc/shells.
    # A coding agent sets it to a bash of its own.
    if [ -t 0 ]; then sudo "$tool" "$@"; else env -u SHELL pkexec "$tool" "$@"; fi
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

record() { git rev-parse HEAD > "$state/applied"; }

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
        modules/laptop.nix | modules/disk.nix) echo Laptop ;;
        modules/* | flake.nix) echo System ;;
        helix/*) echo Editor ;;
        ghostty/*) echo Terminal ;;
        nushell/*) echo Shell ;;
        niri/*) echo "Keys and windows" ;;
        noctalia/* | wallpaper/* | logo/*) echo Desktop ;;
        luciole/*) echo Files ;;
        git/*) echo Git ;;
        zed/*) echo Zed ;;
        agents/* | opencode/*) echo "AI tools" ;;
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

# Days since the last flake.lock change (0 if history is missing).
lock_age() {
    local now at
    now=$(date +%s)
    at=$(git log -1 --format=%at -- flake.lock 2>/dev/null || true)
    echo $(( (now - ${at:-$now}) / 86400 ))
}

cmd_status() {
    if [ -e .git/adopt ] || ! git rev-parse -q --verify HEAD > /dev/null; then
        echo '{"linked": false, "files": [], "ahead": 0, "applied": true}'
        return
    fi
    local files="[]" entry list=() days ahead applied=true other=false aside=false title added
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
    # Since the last update, not the age of nixpkgs: that can be a week old on the day it arrives.
    days=$(lock_age)
    if [ -s "$state/applied" ] && [ "$(cat "$state/applied")" != "$(git rev-parse HEAD)" ]; then applied=false; fi
    [[ "$(git stash list -n 1 --format=%gs)" != *": Discarded "* ]] || aside=true
    # An older system picked in the boot menu, or a try. A restart ends either.
    [ ! -e /nix/var/nix/profiles/system ] || [ "$(readlink -f /run/current-system)" = "$(readlink -f /nix/var/nix/profiles/system)" ] || other=true
    jq -n --argjson files "$files" --argjson count "${#list[@]}" --argjson ahead "$ahead" \
        --argjson days "$days" --argjson applied "$applied" --argjson other "$other" --argjson aside "$aside" \
        --arg title "$title" \
        '{linked: true, files: $files, count: $count, title: $title, ahead: $ahead, days: $days, applied: $applied, other: $other, aside: $aside}'
}

cmd_run() {
    local title=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --name) title=${2:?missing name}; shift 2 ;;
            *) echo "unknown option: $1" >&2; exit 2 ;;
        esac
    done
    [[ "$title" =~ [^[:space:]] ]] || title=""
    begin "${title:-Save}"
    # No edits is fine: this then retries a save that was not sent or not
    # switched to.
    if [ -n "$(git status --porcelain)" ]; then
        git add -A
        commit keep
    fi
    take_in
    deliver
}

# Runs the edits without saving them. A reboot brings the old system back.
cmd_try() {
    begin "Try until restart"
    steps=(build switch)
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
    take_in # before the new commit, so the two cannot clash
    undo=lock
    echo "Getting new versions"
    nix flake update >> "$log" 2>&1 || stop failed "Could not get new versions. Check your connection."
    if ! git diff --quiet -- flake.lock; then
        git add flake.lock
        commit drop # a failed update puts the old versions back
    else
        undo=""
    fi
    deliver
}

# From the hourly timer in modules/home.nix. It waits quietly for a good moment, and
# tries once a day at most. If none comes, the desk service says an update is due.
cmd_auto() {
    [ ! -e .git/adopt ] || exit 0
    [ "$(lock_age)" -ge 7 ] || exit 0
    [ "$(date -r "$state/auto" +%F 2>/dev/null || true)" != "$(date +%F)" ] || exit 0
    [ -z "$(git status --porcelain)" ] || exit 0
    flock -n "$run/lock" true || exit 0 # a save is running
    git fetch -q origin main 2>/dev/null || exit 0 # offline
    touch "$state/auto"
    # Said first, so the question at the end is expected.
    notify-send "Updating" "You can keep working. Approve it when it asks, at the end." || true
    cmd_update
}

# Go back by making a new save whose files equal the old one's. History only
# grows, so this can itself be undone.
cmd_back() {
    local rev
    rev=$(git rev-parse --verify "$1^{commit}")
    begin "Go back to: $(git log -1 --format=%s "$rev")"
    require_clean
    take_in # before the new commit, so the two cannot clash
    # The commit is made first, then moved to, so an edit made since is not lost.
    if ! git diff --quiet HEAD "$rev"; then
        git reset -q --keep "$(git commit-tree -p HEAD -m "$name" "$rev^{tree}")"
        undo=drop
    fi
    deliver
}

cmd_discard() {
    git add -A # `try` leaves new files half added, and stash refuses those
    git stash push -q -m "Discarded $(date +%F\ %T)"
}
cmd_undiscard() { git stash pop -q; }

cmd_history() {
    git log -n 60 --date=format-local:'%m-%d %H:%M' --format='%H%x1f%cd%x1f%s' HEAD \
        | jq -R --arg applied "$(cat "$state/applied" 2>/dev/null || true)" 'split("\u001f") as [$rev, $when, $name]
            | {rev: $rev, when: $when, name: $name, running: ($rev == $applied)}' \
        | jq -s '{saves: .}'
}

case "${1:-}" in
    status) cmd_status ;;
    run) shift; cmd_run "$@" ;;
    try) cmd_try ;;
    update) cmd_update ;;
    auto) cmd_auto ;;
    back) cmd_back "${2:?which save?}" ;;
    discard) cmd_discard ;;
    undiscard) cmd_undiscard ;;
    history) cmd_history ;;
    # -+F: git's pager closes at once when the text fits on one screen.
    show) GIT_PAGER='less -+F' git show --stat --patch "${2:?which save?}" ;;
    log) less "$log" ;;
    *)
        echo "save status | run [--name TEXT] | try | update | auto | back REV" >&2
        echo "     discard | undiscard | history | show REV | log" >&2
        exit 2
        ;;
esac
