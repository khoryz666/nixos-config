# Non-destructive bedtime guard: warns at 22:45 and 22:55, then locks and
# suspends at 23:00 (and every 15 min until 05:45 if woken up). Open windows,
# editors and unsaved buffers stay intact in RAM.
#
# One-night emergency bypass (auto-expires at 06:00 next morning):
#   sudo touch "/run/bedtime-bypass-$(date -d '6 hours ago' +%F)"
{ config, pkgs, lib, username, ... }:
let
  notifyScript = pkgs.writeShellScript "bedtime-notify" ''
    msg="$1"
    uid="$(${pkgs.coreutils}/bin/id -u ${username})"
    if [ -S "/run/user/$uid/bus" ]; then
      ${pkgs.util-linux}/bin/runuser -u ${username} -- \
        ${pkgs.coreutils}/bin/env DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
        ${pkgs.libnotify}/bin/notify-send -u critical "Bedtime Guard" "$msg" || true
    fi
  '';

  suspendScript = pkgs.writeShellScript "bedtime-suspend" ''
    night_key="$(${pkgs.coreutils}/bin/date -d '6 hours ago' +%F)"
    if [ -f "/run/bedtime-bypass-$night_key" ]; then
      exit 0
    fi

    ${notifyScript} "Suspending in 60 seconds. All open work stays safe in RAM."
    ${pkgs.coreutils}/bin/sleep 60

    if [ -f "/run/bedtime-bypass-$night_key" ]; then
      exit 0
    fi

    ${config.systemd.package}/bin/loginctl lock-sessions || true
    ${config.systemd.package}/bin/systemctl suspend
  '';
  # A oneshot service and the timer that starts it at the given calendar times.
  # INTENT: the three steps of the evening differ only in name, text and time.
  timed = name: description: exec: onCalendar: {
    systemd.services.${name} = {
      inherit description;
      serviceConfig = { Type = "oneshot"; ExecStart = exec; };
    };
    systemd.timers.${name} = {
      wantedBy = [ "timers.target" ];
      timerConfig = { OnCalendar = onCalendar; Unit = "${name}.service"; };
    };
  };
in
{
  config = lib.mkMerge [
    (timed "bedtime-warn-15" "Bedtime 15-minute warning"
      "${notifyScript} '10.45pm. Lock tomorrow 1 exact task in Telegram. Laptop suspends at 11.00pm (work stays in RAM).'"
      "*-*-* 22:45:00")
    (timed "bedtime-warn-5" "Bedtime 5-minute warning"
      "${notifyScript} '10.55pm. Laptop suspends in 5 minutes. Unsaved work stays safe in RAM.'"
      "*-*-* 22:55:00")
    # Fires at 23:00 and re-checks every 15 min until 05:45 in case the laptop wakes late.
    (timed "bedtime-suspend" "Suspend laptop at bedtime without closing any apps" "${suspendScript}" [
      "*-*-* 23:00,15,30,45:00"
      "*-*-* 00..05:00,15,30,45:00"
    ])
  ];
}
