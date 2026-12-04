#!/bin/bash
#
# The first day counts from midnight: a fix just after it, without a test,
# fails the check at any time of the day. Git reads a date without a time as
# that day at the time it runs.

# shellcheck source=tests/helpers/history.sh
source "$(dirname "$0")/../../../helpers/history.sh"
history

commit "2026-12-04 00:01" "fix: retry a page"

output=$(SINCE=2026-12-04 "$WORK/.github/test_per_fix.sh" 2>&1) && fail "it passed: $output"
[[ "$output" == *"FAILED: 1 of 1 fixes since 2026-12-04 without a test" ]] || fail "it said: $output"
echo PASS
