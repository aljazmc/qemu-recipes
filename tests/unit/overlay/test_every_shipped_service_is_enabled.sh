#!/bin/bash
#
# Every OpenRC service an overlay ships in etc/init.d is enabled in a runlevel,
# so none is written and then never started.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

for profile in $PROFILES; do
    overlay "$profile" || fail "$profile: the generator failed"
    root=$WORK/$profile/overlay
    for service in "$root"/etc/init.d/*; do
        [ -e "$service" ] || continue
        name=$(basename "$service")
        compgen -G "$root/etc/runlevels/*/$name" > /dev/null || fail "$profile: $name is in etc/init.d, but in no runlevel"
    done
done
echo PASS
