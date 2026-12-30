#!/bin/ash
crontab -l
pidof sing-box
logread -e podkop-list-updater
ls -lh /tmp/sing-box/rulesets/
jq '[.rules[].domain_suffix[]?] | length' /tmp/sing-box/rulesets/main-remote-domains-ruleset.json
jq '[.rules[].ip_cidr[]?] | length' /tmp/sing-box/rulesets/main-remote-subnets-ruleset.json
