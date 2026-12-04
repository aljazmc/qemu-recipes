#!/bin/bash
#
# Without QEMU on the PATH, the smoke test names what is missing and exits
# with 1.

# shellcheck source=tests/helpers/smoke.sh
source "$(dirname "$0")/../../helpers/smoke.sh"
stand_ins

rm "$WORK/bin/qemu-system-x86_64"
output=$(smoke node 2>&1)
status=$?

[ "$status" -eq 1 ] || fail "exit code $status, not 1"
[[ "$output" == *"qemu-system-x86_64 not found"* ]] || fail "it said: $output"
echo PASS
