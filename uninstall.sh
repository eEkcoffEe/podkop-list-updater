#!/bin/ash
set -e
[ "$(id -u)" = 0 ] || exit 1
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
crontab -l > "$TMP"
{ grep -v '/opt/podkop-list-updater/update.sh' "$TMP" || true; } | crontab -
/etc/init.d/cron restart
rm -f /opt/podkop-list-updater/update.sh
crontab -l
