#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SCRIPT="$SCRIPT_DIR/find-open-issue-number-by-title.sh"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/bin"

# Fake gh: serves 3 pages (page 3 holds the target as issue 250); only page 1 unless --paginate,
#  and the --jq filter by running jq on each page.
cat > "$WORK/bin/gh" <<'FAKE'
#!/usr/bin/env bash
set -euo pipefail
args=("$@")
jq_filter=""
pages="1"
for ((i=0; i<${#args[@]}; i++)); do
  if [ "${args[$i]}" = "--paginate" ]; then pages="1 2 3"; fi
  if [ "${args[$i]}" = "--jq" ]; then jq_filter="${args[$((i+1))]}"; fi
done
for page in $pages; do
  jq -c --argjson page "$page" --arg target "$TARGET_TITLE" --argjson pr_number "${PR_NUMBER:-0}" '
    [range(0; (if $page == 3 then 60 else 100 end)) as $i | ($i + ($page - 1) * 100 + 1) as $n
     | {number: $n, title: (if $n == 250 then $target else "other \($n)" end)}
       + (if $n == $pr_number then {pull_request: {}} else {} end)]' <<< 'null' \
    | jq -c "$jq_filter"
done
FAKE
chmod +x "$WORK/bin/gh"

fail=0
check() {
  local name=$1 expected=$2 actual=$3
  if [ "$expected" != "$actual" ]; then
    echo "FAIL: $name: expected '$expected' got '$actual'" >&2
    fail=1
  else
    echo "PASS: $name"
  fi
}

export PATH="$WORK/bin:$PATH"
export REPOSITORY=o/r

run() {
  TARGET_TITLE=$1 ISSUE_TITLE=$2 PR_NUMBER=${3:-0} "$SCRIPT"
}

check "finds an issue located beyond the first 100 open issues" 250 \
  "$(run "[CI] Default branch CI failure" "[CI] Default branch CI failure")"
check "returns nothing when no title matches" "" \
  "$(run "[CI] Default branch CI failure" "[CI] Other")"
check "ignores pull requests with the same title" 250 \
  "$(run "other 5" "other 5" 5)"

exit "$fail"
