#!/bin/bash
#
# Every profile's generator builds its boot overlay on any Linux, without the
# network and without Alpine's build tools, so a mistake in one shows up here
# and not after an ISO build of many minutes.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

count=0
for profile in $PROFILES; do
    count=$((count + 1))
    overlay "$profile" || fail "$profile: the generator failed: $(tail -n 3 "$WORK/$profile/log")"
    [ -s "$WORK/$profile/overlay/etc/apk/world" ] || fail "$profile: no etc/apk/world"
done
[ "$count" -gt 0 ] || fail "no profiles"
echo "PASS: $count profiles"
