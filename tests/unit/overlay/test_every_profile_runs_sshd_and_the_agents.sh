#!/bin/bash
#
# Every VM starts sshd and the monitoring agents on boot: node_exporter and
# Zabbix agent 2, announced by Avahi on the monitoring network.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

for profile in $PROFILES; do
    overlay "$profile" || fail "$profile: the generator failed"
    default=$WORK/$profile/overlay/etc/runlevels/default
    for service in sshd networking node-exporter zabbix-agent2 avahi-daemon monitoring-net; do
        [ -L "$default/$service" ] || fail "$profile: $service is not in the default runlevel"
    done
done
echo PASS
