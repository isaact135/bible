#!/bin/bash
# Prints true if the pull request behind this commit on main passed CI with exactly these files, otherwise false.
# Needs GH_TOKEN, GITHUB_REPOSITORY and GITHUB_SHA.
set -euo pipefail
api() { gh api "repos/$GITHUB_REPOSITORY/$1" --jq "$2"; }
trap 'echo false' ERR # If GitHub can't answer, run the tests.
head=$(api "commits/$GITHUB_SHA/pulls" "[.[] | select(.merge_commit_sha == \"$GITHUB_SHA\")][0].head.sha // empty")
[ -n "$head" ]
[ "$(api "git/commits/$GITHUB_SHA" .tree.sha)" = "$(api "git/commits/$head" .tree.sha)" ]
[ "$(api "actions/workflows/ci.yml/runs?head_sha=$head&event=pull_request&status=success" .total_count)" -gt 0 ]
echo true
