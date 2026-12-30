#!/bin/ash
BASE_URL="https://raw.githubusercontent.com/eEkcoffEe/openwrt-podkop-rules/refs/heads/main"
RULESET_DIR="/tmp/sing-box/rulesets"
TAG="podkop-list-updater"
mkdir -p /var/lock
exec 9>/var/lock/podkop-list-updater.lock
flock -n 9 || exit 0
[ -d "$RULESET_DIR" ] || exit 0
pidof sing-box >/dev/null || exit 0
case "$(date +%M)" in 13|14|15) exit 0 ;; esac
WORKDIR="$(mktemp -d /tmp/podkop-lists.XXXXXX)" || exit 1
trap 'rm -rf "$WORKDIR"' EXIT
. /lib/functions.sh
. /lib/config/uci.sh
. /lib/functions/network.sh
for lib in constants nft helpers sing_box_config_manager sing_box_config_facade logging rulesets; do
    . "/usr/lib/podkop/$lib.sh"
done
config_load "$PODKOP_CONFIG"
update_list() {
    local type="$1" key="$2"
    local source="$WORKDIR/$type.lst" candidate="$WORKDIR/$type.json"
    local target="$RULESET_DIR/main-remote-$type-ruleset.json" count
    [ -s "$target" ] || return 1
    curl -fsSL --connect-timeout 10 --max-time 20 "$BASE_URL/$type.lst" -o "$source" || return 1
    [ -s "$source" ] || return 1
    convert_crlf_to_lf "$source"
    jq -n '{version:3,rules:[]}' > "$candidate" || return 1
    case "$type" in
        domains) import_plain_domain_list_to_local_source_ruleset_chunked "$source" "$candidate" || return 1 ;;
        subnets) import_plain_subnet_list_to_local_source_ruleset_chunked "$source" "$candidate" || return 1 ;;
        *) return 1 ;;
    esac
    count="$(jq -er --arg key "$key" '[.rules[] | .[$key][]?] | length' "$candidate")" || return 1
    [ "$count" -gt 0 ] || return 1
    sing-box rule-set compile --output "$WORKDIR/$type.srs" "$candidate" >/dev/null 2>&1 || return 1
    jq -cS --arg key "$key" '[.rules[] | .[$key][]?] | unique' "$target" > "$WORKDIR/$type.old" || return 1
    jq -cS --arg key "$key" '[.rules[] | .[$key][]?] | unique' "$candidate" > "$WORKDIR/$type.new" || return 1
    cmp -s "$WORKDIR/$type.old" "$WORKDIR/$type.new" && return 0
    if [ "$type" = subnets ]; then
        jq -r '.rules[].ip_cidr[]?' "$candidate" > "$WORKDIR/subnets.validated" || return 1
        nft_add_set_elements_from_file_chunked "$WORKDIR/subnets.validated" "$NFT_TABLE_NAME" "$NFT_COMMON_SET_NAME" || return 1
    fi
    chmod 600 "$candidate"
    mv -f "$candidate" "$target" || return 1
    logger -t "$TAG" "UPDATED: $type, entries=$count"
    return 0
}
update_list domains domain_suffix
DOMAIN_RESULT=$?
update_list subnets ip_cidr
SUBNET_RESULT=$?
[ "$DOMAIN_RESULT" -eq 0 ] || logger -t "$TAG" 'ERROR: domains update failed'
[ "$SUBNET_RESULT" -eq 0 ] || logger -t "$TAG" 'ERROR: subnets update failed'
[ "$DOMAIN_RESULT" -eq 0 ] && [ "$SUBNET_RESULT" -eq 0 ]
