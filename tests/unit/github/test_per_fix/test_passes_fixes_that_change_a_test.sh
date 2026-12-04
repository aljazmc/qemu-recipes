#!/bin/bash
#
# A fix that changes a file under tests/ passes the check, and so do commits
# of other kinds without tests.

# shellcheck source=tests/helpers/history.sh
source "$(dirname "$0")/../../../helpers/history.sh"
history

commit 2026-12-05 "feat: add a periodical"
commit 2026-12-06 "fix: exit with 1 without links" lib/x.sh tests/unit/test_x.sh
commit 2026-12-07 "fix(lib): count missing files" lib/x.sh tests/unit/test_y.sh

output=$(SINCE=2026-12-04 "$WORK/.github/test_per_fix.sh" 2>&1) || fail "it failed: $output"
[ "$output" = "PASS: 2 fixes since 2026-12-04, each with a test" ] || fail "it said: $output"
echo PASS
