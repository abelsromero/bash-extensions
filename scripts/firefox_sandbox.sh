#!/usr/bin/env bash

# Starts Firefox in a bubblewrap sandbox that has no access to the home folder.
# All the data (profile, history, downloads) is in memory and is lost when Firefox stops.
# Usage: firefox_sandbox.sh [FIREFOX_ARGS...]

set -euo pipefail

readonly SANDBOX_HOME="/tmp/home"
readonly SANDBOX_XAUTHORITY="/tmp/.Xauthority"
readonly HOST_XAUTHORITY="${XAUTHORITY:-$HOME/.Xauthority}"
readonly RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

# Each "add_*" function appends its options to this list
BWRAP_ARGS=()

fail() {
  echo "[ERROR] $1" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "$1 not found"
}

require_x11() {
  [[ -n "${DISPLAY:-}" ]] || fail "DISPLAY is not set. This script requires X11"
}

# Host variables can contain home paths and tokens. Set only the necessary ones.
add_clean_environment() {
  BWRAP_ARGS+=(
    --clearenv
    --setenv PATH /usr/bin
    --setenv LANG "${LANG:-C.UTF-8}"
    --setenv HOME "$SANDBOX_HOME"
    --setenv DISPLAY "$DISPLAY"
    --setenv XAUTHORITY "$SANDBOX_XAUTHORITY"
    --setenv XDG_RUNTIME_DIR "$RUNTIME_DIR"
  )
}

add_read_only_system() {
  # Programs and libraries
  BWRAP_ARGS+=(
    --ro-bind /usr /usr
    --symlink usr/bin /bin
    --symlink usr/bin /sbin
    --symlink usr/lib /lib
    --symlink usr/lib /lib64
  )

  # Configuration. /etc/resolv.conf can be a link to the systemd-resolved folder.
  BWRAP_ARGS+=(
    --ro-bind /etc /etc
    --ro-bind-try /run/systemd/resolve /run/systemd/resolve
  )

  # Kernel interfaces and devices. /dev/dri gives access to the GPU.
  BWRAP_ARGS+=(
    --ro-bind /sys /sys
    --proc /proc
    --dev /dev
    --dev-bind-try /dev/dri /dev/dri
  )
}

# The home folder is in /tmp, which is in memory
add_empty_home() {
  BWRAP_ARGS+=(
    --tmpfs /tmp
    --dir "$SANDBOX_HOME"
    --chdir "$SANDBOX_HOME"
  )
}

# These mounts are in /tmp. Thus, they must come after add_empty_home.
add_display() {
  BWRAP_ARGS+=(
    --ro-bind /tmp/.X11-unix /tmp/.X11-unix
    --ro-bind-try "$HOST_XAUTHORITY" "$SANDBOX_XAUTHORITY"
  )
}

add_audio() {
  BWRAP_ARGS+=(
    --dir "$RUNTIME_DIR"
    --ro-bind-try "$RUNTIME_DIR/pulse" "$RUNTIME_DIR/pulse"
  )
}

# Isolate all namespaces, but keep the network.
# --new-session prevents the injection of input into the terminal.
add_isolation() {
  BWRAP_ARGS+=(
    --unshare-all
    --share-net
    --new-session
    --die-with-parent
  )
}

main() {
  require_command bwrap
  require_command firefox
  require_x11

  # The order is important: a mount hides the earlier mounts on the same path
  add_clean_environment
  add_read_only_system
  add_empty_home
  add_display
  add_audio
  add_isolation

  exec bwrap "${BWRAP_ARGS[@]}" firefox --private-window --no-remote "$@"
}

main "$@"
