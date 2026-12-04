#!/bin/bash
#
# Every profile of the smoke test has a generator and an mkimg profile that
# names it as its overlay, and every generator is a profile of the smoke test.

repo=$(cd "$(dirname "$0")/../../.." && pwd) || exit 1
scripts=$repo/aports/scripts
profiles=$(sed -n 's/^PROFILES="\(.*\)"$/\1/p' "$repo/tests/smoke-test.sh")
[ -n "$profiles" ] || { echo "FAIL: no PROFILES in tests/smoke-test.sh" >&2; exit 1; }

failures=0
for profile in $profiles; do
    [ -f "$scripts/genapkovl-$profile.sh" ] || { echo "FAIL: $profile: no genapkovl-$profile.sh" >&2; failures=$((failures + 1)); }
    if ! grep -q "^profile_$profile()" "$scripts/mkimg.$profile.sh" 2> /dev/null; then
        echo "FAIL: $profile: no profile_$profile in mkimg.$profile.sh" >&2; failures=$((failures + 1))
    elif ! grep -q "apkovl=\"aports/scripts/genapkovl-$profile.sh\"" "$scripts/mkimg.$profile.sh"; then
        echo "FAIL: $profile: mkimg.$profile.sh does not use genapkovl-$profile.sh" >&2; failures=$((failures + 1))
    fi
done
for generator in "$scripts"/genapkovl-*.sh; do
    profile=$(basename "$generator" .sh)
    profile=${profile#genapkovl-}
    [[ " $profiles " == *" $profile "* ]] || { echo "FAIL: genapkovl-$profile.sh is not in the smoke test" >&2; failures=$((failures + 1)); }
done
[ "$failures" -eq 0 ] || exit 1
echo PASS
