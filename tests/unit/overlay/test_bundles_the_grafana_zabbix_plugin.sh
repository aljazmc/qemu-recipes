#!/bin/bash
#
# The grafana and zabbix profiles bundle the Grafana Zabbix plugin, checked
# against the SHA-256 grafana.com gives; here a fake one from the stand-in.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

for profile in grafana zabbix; do
    overlay "$profile" || fail "$profile: the generator failed: $(tail -n 3 "$WORK/$profile/log")"
    find "$WORK/$profile/overlay" -path '*alexanderzobnin-zabbix-app/plugin.json' | grep -q . \
        || fail "$profile: the plugin is not in the overlay"
done
echo PASS
