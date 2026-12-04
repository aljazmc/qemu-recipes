#!/bin/bash
#
# The hostname given to a generator names the overlay file, as mkimage.sh
# expects, and ends up in etc/hostname.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

overlay node devbox || fail "the generator failed"

[ -s "$WORK/node/devbox.apkovl.tar.gz" ] || fail "no devbox.apkovl.tar.gz"
[ "$(cat "$WORK/node/overlay/etc/hostname")" = devbox ] || fail "etc/hostname is $(cat "$WORK/node/overlay/etc/hostname")"
echo PASS
