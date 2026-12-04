#!/bin/bash
#
# The build-time settings of a generator, such as the database of the node
# profile, end up in /etc/conf.d of the guest, where its services read them.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

export DB_NAME=shop DB_USER=clerk APP_PORT=4000
overlay node || fail "the generator failed"
conf=$WORK/node/overlay/etc/conf.d/node

grep -q 'shop' "$conf" || fail "DB_NAME is not in etc/conf.d/node"
grep -q 'clerk' "$conf" || fail "DB_USER is not in etc/conf.d/node"
grep -q '4000' "$conf" || fail "APP_PORT is not in etc/conf.d/node"
echo PASS
