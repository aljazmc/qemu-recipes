#!/bin/bash
#
# The smoke test answers a profile it doesn't know with the list of the ones it
# does and exit code 2, before it boots anything.

# shellcheck source=tests/helpers/smoke.sh
source "$(dirname "$0")/../../helpers/smoke.sh"
stand_ins

output=$(smoke php 2>&1)
status=$?

[ "$status" -eq 2 ] || fail "exit code $status, not 2"
[[ "$output" == *"unknown profile 'php' (one of: django"* ]] || fail "it said: $output"
[ ! -e "$WORK/qemu-calls" ] || fail "QEMU ran"
echo PASS
