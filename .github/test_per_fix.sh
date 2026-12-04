#!/bin/bash
#
# Every fix comes with a test: each commit since SINCE whose subject is a
# conventional "fix" (fix: or fix(scope):) has to change a file under tests/,
# the test that fails without the fix. Merges are skipped.
#
# .github/test_per_fix.sh [revision]   the history of HEAD by default

SINCE=${SINCE:-2026-12-04}

cd "$(dirname "$0")/.." || exit 1
revision=${1:-HEAD}
# a day alone starts at midnight: git reads a date without a time as that
# day at the time it runs
since=$SINCE
[[ "$since" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && since="$since 00:00:00"

missing=0
checked=0
while IFS=$'\t' read -r commit subject; do
    [[ "$subject" =~ ^fix(\([^\)]*\))?!?: ]] || continue
    checked=$((checked + 1))
    if ! git diff-tree --root --no-commit-id --name-only -r "$commit" | grep -q '^tests/'; then
        echo "FAIL: ${commit:0:7} $subject: no test changed" >&2
        missing=$((missing + 1))
    fi
done < <(git log --no-merges --since="$since" --format='%H%x09%s' "$revision")

if [ "$missing" -gt 0 ]; then
    echo "FAILED: $missing of $checked fixes since $SINCE without a test" >&2
    exit 1
fi
echo "PASS: $checked fixes since $SINCE, each with a test"
