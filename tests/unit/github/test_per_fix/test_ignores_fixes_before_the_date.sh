#!/bin/bash
#
# Fixes before SINCE, from before the rule, are not checked, and neither are
# merge commits.

# shellcheck source=tests/helpers/history.sh
source "$(dirname "$0")/../../../helpers/history.sh"
history

commit 2026-11-01 "fix: an old fix without a test"
commit 2026-12-05 "docs: say how to run the tests"

output=$(SINCE=2026-12-04 "$WORK/.github/test_per_fix.sh" 2>&1) || fail "it failed: $output"
[ "$output" = "PASS: 0 fixes since 2026-12-04, each with a test" ] || fail "it said: $output"
echo PASS
