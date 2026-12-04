#!/bin/bash
#
# A fix that changes no file under tests/ fails the check, which names it; a
# breaking fix (fix!:) counts as a fix too.

# shellcheck source=tests/helpers/history.sh
source "$(dirname "$0")/../../../helpers/history.sh"
history

commit 2026-12-05 "fix: exit with 1 without links" lib/x.sh tests/unit/test_x.sh
commit 2026-12-06 "fix!: rename the folders"
commit 2026-12-07 "fix: retry a page" lib/x.sh docs/tests.md

output=$(SINCE=2026-12-04 "$WORK/.github/test_per_fix.sh" 2>&1) && fail "it passed: $output"
[[ "$output" == *"fix!: rename the folders: no test changed"* ]] || fail "the breaking fix is not named: $output"
[[ "$output" == *"fix: retry a page: no test changed"* ]] || fail "a test outside tests/ counted: $output"
[[ "$output" == *"FAILED: 2 of 3 fixes since 2026-12-04 without a test" ]] || fail "it said: $output"
echo PASS
