#!/bin/bash
#
# The joomla profile refuses an administrator password shorter than Joomla
# allows, 12 characters, at build time and not on the first boot of the VM.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

JOOMLA_ADMIN_PASSWORD=short1 overlay joomla && fail "a password of 6 characters was taken"
grep -q "JOOMLA_ADMIN_PASSWORD must have at least 12 characters" "$WORK/joomla/log" || fail "no message: $(cat "$WORK/joomla/log")"
[ ! -e "$WORK/joomla/joomla.apkovl.tar.gz" ] || fail "an overlay was written"
echo PASS
