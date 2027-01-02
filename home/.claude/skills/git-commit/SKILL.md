---
name: git-commit
context: fork
description: ALWAYS use this skill to create any git commit. Do not run git commit directly. It creates a commit for the current changes, with a title that summarizes the goal of the PR, a summary of the intent of the changes, and a bullet list of the changes. Use only when the user asks to commit.
---

# Commit

Make a commit only when the user asks for it.

## Steps

1. Run `git status` to find the staged changes, the changes that are not staged, and the untracked files.
2. If there is only one changed file in total (staged, not staged, or untracked), add it with `git add <file>` and go to step 4. Do not ask the user.
3. If there are changes that are not staged or untracked files, and there is more than one changed file:
   1. Show a list of these files. For each file, give a short summary of its changes (use `git diff <file>`, or read the file if it is untracked).
   2. Ask the user which files to add to the commit.
   3. Add only the files that the user selects (`git add <file>`).
4. Run `git diff --staged` to see all the changes for the commit.
5. If the branch name has an issue number, read the issue with `gh issue view <number>` to find the goal of the PR.
6. Write the commit message in the format below. Describe only the staged changes.
7. Show the message to the user. Do not ask the user to approve the message. Continue to the next step immediately.
8. Commit. Use a HEREDOC to keep the format of the message.

## Message format

```
<Title>

<Summary>

* <Verb>s <change>
* <Verb>s <change>

Refactors:
* <Verb>s <change>

closes #<issue-id>
```

### Title

* Summarize the goal of the PR, not the individual changes.
* Start with a verb in the imperative form, for example "Add", "Fix", "Create".
* If the goal of the PR is a version bump (for example a dependency, a plugin, a tool, or the project version), start the title with "Bump". Give the name and the new version, for example "Bump JUnit to 5.11.0". Do not use "Update" or "Upgrade".
* Do not put a period at the end of the title.

### Summary

* Put an empty line between the title and the summary.
* Write one to three short sentences that tell the intent of the changes: the problem and why the changes are necessary.
* Do not repeat the list of changes.
* Put an empty line between the summary and the bullet list.

### Body

* Use a bullet list with `*`. Write one bullet for each change.
* Start each bullet with a verb, for example "Adds", "Updates", "Deletes", "Moves", "Renames". For a version bump, use "Bumps".
* Do not put a period at the end of a bullet.
* Make each bullet very concise. Give only what changed, not why or how.
* Do not include changes to tests. Include them only if they are refactors or architecture changes.
* Do not include updates to the changelog (for example `CHANGELOG.md` or `CHANGELOG.adoc`).

### Refactors

* Put all refactors at the end of the body, in a section with the title `Refactors:`.
* Do not put a `*` before the `Refactors:` title.
* If there are no refactors, do not add the section.

### Issue

* If an issue is associated with the changes, always put `closes #<issue-id>` on the last line, after an empty line.
* An issue is optional. Get the issue number from the branch name or from the request of the user.
* If there is no issue number, do not ask the user for it. Continue with the commit and do not add the `closes` line.

### Trailers

* Do not add a `Co-Authored-By` line or other attribution lines.

## Language

Use ASD-STE100 Simplified Technical English (see `CLAUDE.md`).

## Example

```
Create a user guide to select Windows or Linux

Users did not know which build to use on their system. This guide
helps them to select the correct build and makes the Linux build
easier to find.

* Adds build selection guide
* Adds build selection flow diagram
* Adds "docs" Makefile goal
* Shows Linux build first in README

Refactors:
* Moves shared login steps to "First start"

closes #126
```
