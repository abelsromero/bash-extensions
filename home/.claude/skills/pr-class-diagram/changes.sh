#!/usr/bin/env bash
# Shows all changes of the current code against the base branch:
# commits of the branch, staged, unstaged, and untracked files.
# Usage: changes.sh [base-ref]
# Read-only: it does not change the repository.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"

# Prefer "upstream" (forks), then "origin", then the local branch.
resolve() {
  local ref
  for ref in "refs/remotes/upstream/$1" "refs/remotes/origin/$1" "$1"; do
    if git rev-parse --verify --quiet "$ref^{commit}" >/dev/null; then
      echo "$ref"
      return 0
    fi
  done
  return 1
}

base=""
if [ $# -gt 0 ] && [ -n "$1" ]; then
  base=$(resolve "$1") || { echo "Base not found: $1" >&2; exit 1; }
else
  names=()
  pr_base=$(gh pr view --json baseRefName -q .baseRefName 2>/dev/null || true)
  [ -n "$pr_base" ] && names+=("$pr_base")
  for remote in upstream origin; do
    head=$(git symbolic-ref --quiet --short "refs/remotes/$remote/HEAD" 2>/dev/null || true)
    [ -n "$head" ] && names+=("${head#"$remote"/}")
  done
  names+=(main master)
  for name in "${names[@]}"; do
    base=$(resolve "$name") && break
  done
  [ -n "$base" ] || { echo "Cannot find the base branch. Give it as an argument." >&2; exit 1; }
fi

merge_base=$(git merge-base "$base" HEAD) || { echo "No common commit with $base" >&2; exit 1; }

echo "ROOT: $root"
echo "BRANCH: $(git branch --show-current)"
echo "BASE: $base"
echo "MERGE_BASE: $merge_base"
echo
echo "== COMMITS =="
git log --oneline "$merge_base..HEAD"
echo
echo "== UNCOMMITTED =="
git status --short --untracked-files=all
echo
echo "== CHANGED FILES (merge base to working tree) =="
git diff --no-ext-diff -M --name-status "$merge_base"
git ls-files --others --exclude-standard | sed 's/^/?\t/'
