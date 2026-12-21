#!/usr/bin/env bash

_log_info() {
  echo "[INFO] $*"
}

_log_warn() {
  echo "[WARN] $*" >&2
}

_log_error() {
  echo "[ERROR] $*" >&2
}

_log_fatal() {
  _log_error "$@"
  exit 1
}
