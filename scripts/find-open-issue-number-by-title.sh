#!/usr/bin/env bash
set -euo pipefail

if [ -z "${REPOSITORY:-}" ]; then
  echo "REPOSITORY environment variable is required" >&2
  exit 1
fi
if [ -z "${ISSUE_TITLE:-}" ]; then
  echo "ISSUE_TITLE environment variable is required" >&2
  exit 1
fi

gh api --paginate "repos/${REPOSITORY}/issues?state=open&per_page=100" \
  --jq '.[] | select(.pull_request == null) | {number, title}' \
  | jq -r --arg title "$ISSUE_TITLE" 'select(.title == $title) | .number' \
  | head -n1
