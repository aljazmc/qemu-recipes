#!/bin/bash
#
# The OpenRC services and the scripts the generators write from their here
# documents, which ShellCheck never sees, are valid shell: sh -n accepts them.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

checked=0
for profile in $PROFILES; do
    overlay "$profile" || fail "$profile: the generator failed"
    while IFS= read -r file; do
        head -n 1 "$file" | grep -qE '^#! */(sbin/openrc-run|bin/sh|bin/ash)' || continue
        checked=$((checked + 1))
        sh -n "$file" 2> "$WORK/syntax" || fail "$profile: ${file#"$WORK/$profile/overlay/"}: $(cat "$WORK/syntax")"
    done < <(find "$WORK/$profile/overlay" -type f)
done
[ "$checked" -gt 0 ] || fail "no scripts found"
echo "PASS: $checked scripts"
