#!/bin/bash
#
# Run every test, tests/**/test_*.sh, one bash each, and say which failed.
# A test is a script of its own that exits non-zero when it fails.
#
# bash tests/run.sh [folder...]   e.g. bash tests/run.sh tests/unit

cd "$(dirname "$0")/.." || exit 1
[ $# -gt 0 ] || set -- tests

failed=()
count=0
while IFS= read -r test; do
    count=$((count + 1))
    if ! bash "$test" > /dev/null 2> "${TMPDIR:-/tmp}/run.$$.err"; then
        failed+=("$test")
        echo "FAIL: $test" >&2
        sed 's/^/    /' "${TMPDIR:-/tmp}/run.$$.err" >&2
    fi
done < <(find "$@" -name 'test_*.sh' -type f | sort)
rm -f "${TMPDIR:-/tmp}/run.$$.err"

if [ "$count" -eq 0 ]; then
    echo "no tests in $*" >&2
    exit 1
fi
if [ ${#failed[@]} -gt 0 ]; then
    echo "FAILED: ${#failed[@]} of $count tests" >&2
    exit 1
fi
echo "PASS: $count tests"
