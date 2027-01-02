---
name: start-work
description: Creates a new git branch or a new git worktree, makes the requested changes there, and stops without a commit. Use when the user asks to create a branch or a worktree to do some work, or to start work on a GitHub issue. Also use when the user asks only to create a branch or a worktree.
argument-hint: "[worktree] <task or issue number>"
---

# Start work

Create a branch or a worktree, make the changes, and stop. Do not commit and do not push.

Request: $ARGUMENTS

## 1. Select the mode

* **Worktree**: the user says "worktree".
* **Branch**: all other requests. This is the default. Do not ask the user which mode to use.

If the request does not say what work to do, and the conversation does not show it, ask the user.

## 2. Make the branch name

* If the work has a GitHub issue, read it with `gh issue view <ID>`. Use the name `issue-<ID>-<short-description>`, with the description from the issue title. Example: issue 42, "Fix init failure when multiple slugs are found", becomes `issue-42-fix-init-failure-multiple-slugs`.
* If there is no issue, use only the short description. Example: `configure-rolling-file-appender`.
* Use 3 to 6 words, in lowercase, with `-` between words. Remove punctuation and special characters.
* If the user gives a branch name, use that name.

## 3. Find the base

1. Run `git fetch origin`.
2. Find the default branch with `git symbolic-ref --short refs/remotes/origin/HEAD`. If this fails, run `git remote set-head origin --auto` and try again.
3. Use the result (for example `origin/main`) as `<base>`. If the user gives a different base, use that base.
4. If the repository has no remote, use the local default branch as `<base>`.

Make sure that the branch name does not exist: `git branch --list <name>` and `git ls-remote --heads origin <name>`. If it exists, tell the user and stop.

## 4. Create the workspace

### Branch mode

1. Run `git status --short`. If there are uncommitted changes, show them and ask the user what to do. Do not stash, discard, or move them without approval.
2. Run `git switch --no-track -c <name> <base>`.

### Worktree mode

Uncommitted changes in the current folder are not a problem, because the worktree does not change them. If there are such changes, tell the user that the worktree does not contain them.

1. Find the main folder of the repository: the first line of `git worktree list --porcelain`.
2. Use the path `<parent of main folder>/<repository name>-worktrees/<name>`.
3. Run `git worktree add --no-track -b <name> <path> <base>`.
4. Do all subsequent work in the worktree. Use absolute paths below `<path>` to read and edit files, and run commands with `cd <path> && ...`. Do not edit files in the original folder.
5. Files that git ignores (for example `.env` or `node_modules`) are not in the worktree. Install dependencies if the work needs them. If a local configuration file is missing, tell the user. Do not copy files that can contain secrets without approval.

## 5. Make the changes

If the user asked only for a branch or a worktree, skip this step.

1. Make the requested changes. Obey the `CLAUDE.md` rules, including the rule about tests.
2. Run the applicable tests.

## 6. Stop and report

Do not commit, push, or open a pull request. Keep all changes uncommitted, also if the work is complete. The user reviews them first.

Report:

* The branch name and, in worktree mode, the absolute path
* A short summary of the changes
* The test results, including failures and tests that you did not run
