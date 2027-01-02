#!/usr/bin/env bash
# Usage: install.sh [--continue <worktree> | --abort <worktree>]
# Exit code 2: a merge conflict. The worktree stays available for the fix.
set -euo pipefail

upstream="faulker/ccsm"
upstream_url="https://github.com/$upstream.git"
author="abelsromero"
repo="${CCSM_REPO:-$HOME/github/ccsm}"
install_dir="${CCSM_INSTALL_DIR:-$HOME/.local/bin}"
branch_prefix="tmp/ccsm-install-"
action="${1:-start}"

fail() {
  echo "ERROR: $*" >&2
  exit 1
}

git -C "$repo" rev-parse --git-dir >/dev/null 2>&1 ||
  fail "no git clone in $repo. Set CCSM_REPO."
repo="$(cd "$repo" && pwd)"

keep_worktree=false
cleanup() {
  if "$keep_worktree"; then return; fi
  cd "$repo"
  git worktree remove --force "$worktree" >/dev/null 2>&1 || true
  git branch -D "$branch" >/dev/null 2>&1 || true
  rmdir "$(dirname "$worktree")" 2>/dev/null || true
}

# rerere stores each conflict fix and uses it again in the next run.
merge_git() {
  git -c commit.gpgsign=false -c core.editor=true \
    -c rerere.enabled=true -c rerere.autoupdate=true "$@" </dev/null
}

stop_on_conflict() {
  if [[ -n "$(git ls-files -u)" ]]; then
    keep_worktree=true
    echo "CONFLICT in worktree: $worktree" >&2
    git diff --name-only --diff-filter=U >&2
    exit 2
  fi
}

case "$action" in
  start)
    branch="$branch_prefix$(date +%Y%m%d-%H%M%S)-$$"
    worktree="$(mktemp -d)/ccsm"
    trap cleanup EXIT
    git -C "$repo" fetch --no-tags "$upstream_url" main
    git -C "$repo" worktree add --no-track -b "$branch" "$worktree" FETCH_HEAD
    cd "$worktree"
    echo "Upstream main: $(git log -1 --format='%h %s')"
    ;;
  --continue | --abort)
    worktree="${2:?Give the worktree path}"
    branch="$(git -C "$worktree" symbolic-ref --short HEAD)"
    [[ "$branch" == "$branch_prefix"* ]] || fail "$worktree is not a ccsm-install worktree."
    trap cleanup EXIT
    if [[ "$action" == "--abort" ]]; then exit 0; fi
    cd "$worktree"
    stop_on_conflict
    if git rev-parse -q --verify MERGE_HEAD >/dev/null; then
      merge_git merge --continue
    fi
    ;;
  *) fail "unknown option: $action" ;;
esac

prs="$(gh pr list -R "$upstream" --author "$author" --state open --limit 100 \
  --json number,title --jq 'sort_by(.number)[] | "\(.number)\t\(.title)"')"
[[ -n "$prs" ]] || echo "No open PRs from $author."

while IFS=$'\t' read -r number title; do
  [[ -n "$number" ]] || continue
  git fetch -q --no-tags "$upstream_url" "pull/$number/head" </dev/null
  if git merge-base --is-ancestor FETCH_HEAD HEAD; then
    echo "PR #$number is already merged: $title"
    continue
  fi
  echo "Merging PR #$number: $title"
  if ! merge_git merge --no-ff -m "Merge PR #$number: $title" FETCH_HEAD; then
    stop_on_conflict
    git rev-parse -q --verify MERGE_HEAD >/dev/null || fail "cannot merge PR #$number."
    echo "Used the stored conflict fix for PR #$number."
    merge_git merge --continue
  fi
done <<<"$prs"

# Use the target folder of the clone as the build cache.
export CARGO_TARGET_DIR="$repo/target"
cargo build --release

mkdir -p "$install_dir"
# --remove-destination lets cp replace the binary while ccsm is in use.
cp --remove-destination "$CARGO_TARGET_DIR/release/ccsm" "$install_dir/"
echo "Installed: $install_dir/ccsm"
