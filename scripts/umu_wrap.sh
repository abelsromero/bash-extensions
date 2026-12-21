#!/usr/bin/env bash

# Starts a Windows game with umu-run and remembers its configuration in the current folder.

set -euo pipefail

source "$(dirname "$(readlink -f "$0")")/../shared/log.sh"

# Use the physical path, because symbolic links to the folder do not exist in the sandbox
cd -P .

readonly CONFIG_FILE="$PWD/umu_wrap.properties"
readonly CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
readonly DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
readonly UMU_DIR="$DATA_DIR/umu"
readonly PROTON_DIR="$DATA_DIR/Steam/compatibilitytools.d"
readonly RELEASES_URL="https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases"

# Game configuration. Set from the arguments, then from the properties file.
game_id=""
exe=""
proton=""
sandbox=""
clean="no"

usage() {
  cat <<USAGE
Usage: $(basename "$0") [--proton VERSION] [--sandbox | --no-sandbox] [GAMEID EXE_PATH]
       $(basename "$0") --clean
  GAMEID            umu game id. The Wine prefix is the folder 'GAMEID_prefix' in the current folder
  EXE_PATH          path to the game executable
  --proton VERSION  GE-Proton release (for example GE-Proton10-34), name of an installed Proton, or 'latest'
  --sandbox         run the game with bwrap: it can only write to the current folder and cannot see the home folder (default)
  --no-sandbox      run the game without bwrap
  --clean           delete the Wine prefix and the properties file of the current folder, after a confirmation

The values are saved in '$(basename "$CONFIG_FILE")' in the current folder.
If that file exists, GAMEID and EXE_PATH are optional. New values replace the saved values.
If there is no Proton version, the latest GE-Proton release is used and saved.
If the Proton version is not installed, it is downloaded to $PROTON_DIR
USAGE
}

usage_error() {
  usage >&2
  exit 1
}

## Configuration

parse_arguments() {
  local positional=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -h | --help)
        usage
        exit 0
        ;;
      --proton)
        [[ -n "${2:-}" ]] || _log_fatal "--proton requires a version"
        proton="$2"
        shift 2
        ;;
      --sandbox)
        sandbox="yes"
        shift
        ;;
      --no-sandbox)
        sandbox="no"
        shift
        ;;
      --clean)
        clean="yes"
        shift
        ;;
      -*)
        usage_error
        ;;
      *)
        positional+=("$1")
        shift
        ;;
    esac
  done

  case "${#positional[@]}" in
    0) ;;
    2)
      game_id="${positional[0]}"
      exe="${positional[1]}"
      ;;
    *) usage_error ;;
  esac

  if [[ "$clean" == "yes" && -n "$game_id$exe$proton$sandbox" ]]; then
    _log_fatal "--clean does not accept other arguments"
  fi
}

# Prints the value of a key in the properties file (empty if not found)
read_property() {
  local -r key="$1"
  sed -n "s/^$key=//p" "$CONFIG_FILE" | tail -n 1
}

# Uses the saved values for the configuration that is not in the arguments
load_saved_config() {
  [[ -f "$CONFIG_FILE" ]] || return 0

  _log_info "Using $CONFIG_FILE"
  if [[ -z "$game_id" && -z "$exe" ]]; then
    game_id="$(read_property gameid)"
    exe="$(read_property exe)"
  fi
  if [[ -z "$proton" ]]; then
    proton="$(read_property proton)"
  fi
  if [[ -z "$sandbox" ]]; then
    sandbox="$(read_property sandbox)"
  fi
}

save_config() {
  cat > "$CONFIG_FILE" <<CONFIG
gameid=$game_id
exe=$exe
proton=$proton
sandbox=$sandbox
CONFIG
}

validate_game_id() {
  if [[ -z "$game_id" || "$game_id" == */* || "$game_id" == "." || "$game_id" == ".." ]]; then
    _log_fatal "Invalid GAMEID: '$game_id'"
  fi
}

validate_config() {
  if [[ -z "$game_id" && -z "$exe" ]]; then
    usage_error
  fi
  validate_game_id
  if [[ ! "$proton" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
    _log_fatal "Invalid Proton version: '$proton'"
  fi
  if [[ ! -f "$exe" ]]; then
    _log_fatal "Executable not found: $exe"
  fi
  case "$sandbox" in
    yes) validate_sandbox ;;
    no) ;;
    *) _log_fatal "Invalid sandbox value: '$sandbox'. Use 'yes' or 'no'" ;;
  esac
}

# The sandbox gives access to the current folder, so that folder must not contain the home folder
validate_sandbox() {
  local home_path exe_path
  home_path="$(realpath -- "$HOME")"
  exe_path="$(realpath -- "$exe")"

  if [[ "$home_path/" == "${PWD%/}/"* ]]; then
    _log_fatal "The sandbox cannot run in '$PWD', because it contains the home folder"
  fi
  if [[ "$exe_path" != "$PWD/"* ]]; then
    _log_fatal "With --sandbox, the executable must be in the current folder: $exe_path"
  fi
  if [[ -z "${DISPLAY:-}" ]]; then
    _log_fatal "DISPLAY is not set. The sandbox requires X11"
  fi
}

prefix_path() {
  echo "$PWD/${game_id}_prefix"
}

# Deletes the Wine prefix and the properties file. The prefix can contain saved games, so this asks first.
clean_game() {
  [[ -f "$CONFIG_FILE" ]] || _log_fatal "Nothing to clean: $CONFIG_FILE not found"
  game_id="$(read_property gameid)"
  validate_game_id

  local targets=("$CONFIG_FILE")
  local prefix
  prefix="$(prefix_path)"
  if [[ -e "$prefix" || -L "$prefix" ]]; then
    targets=("$prefix" "${targets[@]}")
  fi

  echo "This deletes these items, and the saved games in the prefix:"
  printf '  %s\n' "${targets[@]}"

  local answer=""
  read -r -p "Continue? [y/N] " answer || true
  if [[ "$answer" != [yY] ]]; then
    _log_info "Cancelled"
    return
  fi

  rm -rf -- "${targets[@]}"
  _log_info "Deleted"
}

check_required_tools() {
  local tool
  for tool in umu-run curl jq; do
    command -v "$tool" >/dev/null 2>&1 || _log_fatal "$tool not found"
  done
  if [[ "$sandbox" == "yes" ]]; then
    command -v bwrap >/dev/null 2>&1 || _log_fatal "bwrap not found"
  fi
}

## Proton

is_proton_installed() {
  local -r name="$1"
  [[ -f "$PROTON_DIR/$name/proton" ]]
}

# Prints the download URL of the x86_64 archive of a release ('latest' or 'tags/<release>').
# Old releases have no architecture in the file name, so this ignores the ARM archives.
find_archive_url() {
  local -r release="$1"
  local json
  json="$(curl -fsSL "$RELEASES_URL/$release")" || return 1
  jq -er '
    [ .assets[]
      | select(.name | endswith(".tar.gz"))
      | select(.name | test("aarch64|arm64") | not)
      | .browser_download_url
    ][0]' <<< "$json"
}

# Runs in a subshell, so that the trap always removes the temporary files
install_proton() (
  url="$1"
  archive="$(basename "$url")"
  name="${archive%.tar.gz}"

  mkdir -p "$PROTON_DIR" "$CACHE_DIR"
  tmp="$(mktemp -d "$CACHE_DIR/umu_wrap.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT
  cd "$tmp"

  _log_info "Downloading $archive"
  curl -fL --progress-bar -o "$archive" "$url"
  curl -fsSL -o checksum "${url%.tar.gz}.sha512sum"
  sha512sum --check --strict checksum

  _log_info "Installing $name in $PROTON_DIR"
  tar -xzf "$archive"
  [[ -f "$name/proton" ]] || _log_fatal "Unexpected content in $archive"
  mv -T "$name" "$PROTON_DIR/$name"
)

# Changes 'proton' to the name of an installed Proton. Downloads it if necessary.
resolve_proton() {
  local release="latest"

  if [[ "$proton" != "latest" ]]; then
    # GE-Proton 11 and later add the architecture to the folder name, but not to the release name
    local name
    for name in "$proton" "$proton-x86_64"; do
      if is_proton_installed "$name"; then
        proton="$name"
        return
      fi
    done
    release="tags/${proton%-x86_64}"
  fi

  local url
  url="$(find_archive_url "$release")" || _log_fatal "Cannot find a GE-Proton x86_64 release for '$proton'"
  proton="$(basename "$url" .tar.gz)"

  if ! is_proton_installed "$proton"; then
    install_proton "$url"
  fi
}

## Sandbox

# Replaces the script with umu-run in a bwrap sandbox
exec_in_sandbox() {
  local -r exe_path="$1"
  local -r runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  local -r xauthority="${XAUTHORITY:-$HOME/.Xauthority}"
  local -r sandbox_xauthority="/tmp/.Xauthority"

  if [[ ! -d "$UMU_DIR" ]]; then
    _log_fatal "umu runtime not found in $UMU_DIR. Run a game one time with --no-sandbox to install it"
  fi

  # Start with an empty environment, because variables can contain tokens.
  # Keep only the variables that configure the display language, Proton and umu.
  local environment=(
    --clearenv
    --setenv PATH /usr/bin
    --setenv HOME "$HOME"
    --setenv XDG_DATA_HOME "$DATA_DIR"
    --setenv XDG_RUNTIME_DIR "$runtime_dir"
    --setenv DISPLAY "$DISPLAY"
    --setenv XAUTHORITY "$sandbox_xauthority"
  )
  local name
  for name in $(compgen -e | grep -E '^(GAMEID|STORE|LANG|LC_.*|(PROTON|WINE|UMU_|DXVK_|VKD3D_|MANGOHUD).*)$'); do
    environment+=(--setenv "$name" "${!name}")
  done
  # The sandbox discards the changes to the runtime, so an update here would repeat each time
  environment+=(--setenv UMU_RUNTIME_UPDATE 0)

  local -r system=(
    --ro-bind /usr /usr
    --symlink usr/bin /bin
    --symlink usr/bin /sbin
    --symlink usr/lib /lib
    --symlink usr/lib /lib64
    --ro-bind /etc /etc
    --ro-bind-try /run/systemd/resolve /run/systemd/resolve
    --ro-bind /sys /sys
    --proc /proc
  )

  local -r devices=(
    --dev /dev
    --dev-bind-try /dev/dri /dev/dri
    --dev-bind-try /dev/input /dev/input
    --dev-bind-try /dev/ntsync /dev/ntsync
    --ro-bind-try /run/udev /run/udev
  )

  # The order is important: a later mount goes on top of an earlier one.
  # umu and Proton must be able to write to their folders. The overlays keep those changes in memory,
  # so that a game cannot change files that other games run without a sandbox.
  # The properties file is read-only, so that a game cannot disable its own sandbox.
  local -r files=(
    --tmpfs /tmp
    --tmpfs "$HOME"
    --bind "$PWD" "$PWD"
    --ro-bind "$CONFIG_FILE" "$CONFIG_FILE"
    --overlay-src "$UMU_DIR" --tmp-overlay "$UMU_DIR"
    --overlay-src "$PROTONPATH" --tmp-overlay "$PROTONPATH"
    --chdir "$(dirname "$exe_path")"
  )

  local -r display_and_audio=(
    --ro-bind /tmp/.X11-unix /tmp/.X11-unix
    --ro-bind-try "$xauthority" "$sandbox_xauthority"
    --dir "$runtime_dir"
    --ro-bind-try "$runtime_dir/pulse" "$runtime_dir/pulse"
  )

  local -r isolation=(
    --unshare-all
    --share-net
    --new-session
    --die-with-parent
  )

  exec bwrap \
    "${environment[@]}" \
    "${system[@]}" \
    "${devices[@]}" \
    "${files[@]}" \
    "${display_and_audio[@]}" \
    "${isolation[@]}" \
    umu-run "$exe_path"
}

## Game

start_game() {
  local exe_path
  exe_path="$(realpath -- "$exe")"

  export GAMEID="$game_id"
  WINEPREFIX="$(prefix_path)"
  export WINEPREFIX
  export PROTONPATH="$PROTON_DIR/$proton"

  _log_info "GAMEID: $GAMEID"
  _log_info "WINEPREFIX: $WINEPREFIX"
  _log_info "PROTONPATH: $PROTONPATH"
  _log_info "Executable: $exe_path"
  _log_info "Sandbox: $sandbox"

  if [[ "$sandbox" == "yes" ]]; then
    exec_in_sandbox "$exe_path"
  fi
  # Some games find their files relative to the working folder
  cd "$(dirname "$exe_path")"
  exec umu-run "$exe_path"
}

main() {
  parse_arguments "$@"
  if [[ "$clean" == "yes" ]]; then
    clean_game
    return
  fi

  load_saved_config
  proton="${proton:-latest}"
  sandbox="${sandbox:-yes}"

  validate_config
  check_required_tools
  resolve_proton
  save_config
  start_game
}

main "$@"
