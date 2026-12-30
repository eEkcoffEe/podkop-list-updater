#!/bin/ash
set -e
DIR=/opt/podkop-list-updater
SRC="$(cd "$(dirname "$0")" && pwd)"
[ "$(id -u)" = 0 ] || exit 1
for cmd in curl jq flock sing-box nft crontab; do command -v "$cmd" >/dev/null || exit 1; done
ash -n "$SRC/update.sh"
mkdir -p "$DIR"
[ "$SRC" = "$DIR" ] || cp "$SRC/update.sh" "$DIR/update.sh"
chmod 755 "$DIR/update.sh"
"$DIR/update.sh"
(crontab -l 2>/dev/null || true) > "$DIR/crontab.backup"
{ grep -v -e '/opt/podkop-domain-updater/update.sh' -e '/opt/podkop-list-updater/update.sh' "$DIR/crontab.backup" || true; echo '* * * * * /opt/podkop-list-updater/update.sh'; } | crontab -
/etc/init.d/cron restart
crontab -l
