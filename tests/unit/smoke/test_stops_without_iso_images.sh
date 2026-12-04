#!/bin/bash
#
# Without a profile named and without ISO images in iso/, the smoke test says
# to build one first and exits with 1.

# shellcheck source=tests/helpers/smoke.sh
source "$(dirname "$0")/../../helpers/smoke.sh"
stand_ins

# shellcheck disable=SC2119 # no profile at all, on purpose
output=$(smoke 2>&1)
status=$?

[ "$status" -eq 1 ] || fail "exit code $status, not 1"
[[ "$output" == *"no ISO images in iso/, build one first"* ]] || fail "it said: $output"
echo PASS
