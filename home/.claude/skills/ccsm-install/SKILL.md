---
name: ccsm-install
description: Builds and installs ccsm from upstream main plus all open PRs from abelsromero. Use when the user asks to install, update, or rebuild ccsm.
---

# Install ccsm

1. Run the script. Set the Bash timeout to 600000 ms, because the build can be slow.

   ```bash
   bash ~/.claude/skills/ccsm-install/install.sh
   ```

2. Tell the user which PRs the script merged, the upstream commit, and the path of the installed binary.

The script does these steps:

1. Creates a temporary branch from `main` of https://github.com/faulker/ccsm, in a temporary worktree. The current branch and files of the local clone do not change.
2. Merges all open PRs from `abelsromero`, from the lowest number to the highest.
3. Runs `cargo build --release`.
4. Copies the binary to `$HOME/.local/bin`.
5. Deletes the temporary branch and the worktree, also after a failure. Only a merge conflict keeps them.

The script copies the binary only after a successful build. Thus, a failure does not change the installed binary.

## If there is a merge conflict (exit code 2)

Conflicts are expected. Fix them yourself: the script does only the mechanical steps. It shows the path of the worktree and the files with conflicts.

1. Read the conflicts in the worktree. Find the intent of each PR with `gh pr view <number> -R faulker/ccsm` and `gh pr diff <number> -R faulker/ccsm`.
2. Write a result that keeps the intent of all the PRs and of upstream `main`. Change the code around the conflict if it is necessary, for example after a rename in upstream. Ask the user only if the intents are incompatible. Do not skip a PR without approval.
3. Add the files with `git -C <worktree> add <file>`. Do not run `git commit`: the script completes the merge.
4. In the worktree, run `CARGO_TARGET_DIR=$HOME/github/ccsm/target cargo test` for the modules that had conflicts.
5. Continue with `bash ~/.claude/skills/ccsm-install/install.sh --continue <worktree>`. If there is a new conflict, do these steps again.
6. Tell the user how you fixed each conflict.

To stop and delete the worktree, use `--abort <worktree>`.

Git `rerere` stores each fix in the local clone. The script uses the fix again if the same conflict occurs in the next run.

## If the build fails

Show the compiler error. Do not change the source code unless the user asks for it.

Do not push the temporary branch.

## Options

Set these environment variables only if the default values are not correct:

* `CCSM_REPO`: path of the local clone. Default: `$HOME/github/ccsm`.
* `CCSM_INSTALL_DIR`: folder for the binary. Default: `$HOME/.local/bin`.
