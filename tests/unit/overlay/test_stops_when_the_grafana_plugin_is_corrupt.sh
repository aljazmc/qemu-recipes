#!/bin/bash
#
# A Grafana Zabbix plugin whose SHA-256 differs from the one grafana.com gives
# stops the build of the grafana profile, instead of shipping it.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

sha256sum /dev/null | cut -d' ' -f1 > "$WORK/plugin/sha256"
overlay grafana && fail "a plugin with the wrong checksum was bundled"
grep -q "could not bundle the Grafana Zabbix plugin" "$WORK/grafana/log" || fail "no message: $(cat "$WORK/grafana/log")"
echo PASS
