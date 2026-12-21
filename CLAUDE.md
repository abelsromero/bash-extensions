# CLAUDE.md

This repository contains personal Bash and Zsh customizations.

## Installation

The user clones this repository to `~/.${USER}_ext`, and `.zshrc` in the user home loads `bootstrap.sh`.

## Bootstrap process

`bootstrap.sh` is the entry point. Each new shell runs these steps in order:

1. The `.zshrc` in the user home loads `bootstrap.sh`.
2. `bootstrap.sh` sets `__MY_TOOLS_PATH` to the installation folder. Use this variable to find files of this repository in `.zshrc` and `modules`.
3. It sets the general aliases and small functions.
4. If `$SHELL` is `/bin/zsh` or `/usr/bin/zsh`, it loads:
   1. `.zshrc` from this repository.
   2. All the files in `shared`.
   3. All the files in `modules`.
5. It adds more folders to `PATH`.

With other shells, step 4 does not run. `bootstrap.sh` does not load `.bashrc`.

## Repository structure

Root files:

- `.zshrc`, `.bashrc`: Shell configuration (prompt, options, completion and `fpath`).
- `README.adoc`: Installation steps and general documentation.

Folders:

- `modules`: Optional groups of aliases and functions for one tool or platform, for example `docker_k8s.sh`, `sdkman.sh` or `macos.sh`. `bootstrap.sh` loads all the files in this folder. To add a feature, add a new `.sh` file here.
- `scripts`: Executable scripts that the user runs directly or that other tools call. This folder is in the `PATH`.
- `shared`: Utility functions that other scripts and modules use. `bootstrap.sh` loads all the files in this folder.
- `functions`: Zsh functions and completions from other projects, for example `gradle-completion-<version>`. `.zshrc` adds each folder to `fpath` (newest version first). Git ignores this folder. Do not edit these files: scripts such as `scripts/install_gradle_completion.sh` download them.
- `home`: Configuration files that the user copies to the home folder, for example `.gitconfig` and `.vimrc`.

Files and folders with the `_` prefix are ignored by git. Use them for local files that must not be committed.

## Bash scripts

Write Bash scripts so that a human can read them easily.

### Structure

- Start each script with `#!/usr/bin/env bash` and `set -euo pipefail`.
- Put constants at the top of the script. Declare them with `readonly`.
- Put the logic in small functions. Each function must do one task.
- Give each function a name that tells what it does, for example `set_github_ssh_key`.
- Put a `main` function at the end of the script and call it with `main "$@"`.
  - `main` must read as a list of steps. Keep the details in the other functions.
- Keep the order: shebang, options, constants, functions, `main`.

### Variables

- Use names that tell what the value is. Do not use names with one letter, except for loop counters.
- In functions, declare variables with `local`. Use `local -r` if the value does not change.
- Give a name to each function argument at the start of the function, for example `local -r key="$1"`. Do not use `$1`, `$2` in the body of the function.
- Always put variables in double quotes, for example `"$file"`.

### Readability

- Use 2 spaces for indentation.
- Use `[[ ... ]]` for tests, not `[ ... ]`.
- Use `$(...)` for command substitution, not backticks.
- Use long options when the command supports them, for example `grep --quiet` and not `grep -q`, if this makes the command easier to understand.
- Split long commands on more than one line with `\`. Put one option on each line.
- Do not put many commands on one line with `;` or `&&` if this makes the line difficult to read.
- Use early `return` or `exit` to stop nested `if` blocks.
- Do not use complex one-liners (long `sed`, `awk` or pipe chains). Put them in a function with a name that tells what they do.

### Comments

- Use as few comments as possible. Make the code clear with good names for functions and variables.
- Do not add comments that tell what the code does or that repeat the code.
- Add a comment only when the code cannot tell the reason, for example a workaround, a non-obvious limitation or a complex regular expression. Keep it to one line if possible.

### Messages

- Use the functions in `shared/log.sh` for all messages. Do not write `echo "[INFO] ..."` or other log functions in scripts.
  - `_log_info`: prints `[INFO]` messages to stdout.
  - `_log_warn`: prints `[WARN]` messages to stderr.
  - `_log_error`: prints `[ERROR]` messages to stderr.
  - `_log_fatal`: prints an `[ERROR]` message and stops the script with `exit 1`.
- In `scripts`, load the library after `set -euo pipefail`:
  `source "$(dirname "$(readlink -f "$0")")/../shared/log.sh"`
- Do not load the library in `modules`: `bootstrap.sh` loads `shared` before `modules`. Do not use `_log_fatal` in `modules`, because `exit` closes the user shell.
- Error messages must tell what is wrong and, if possible, how to fix it.
