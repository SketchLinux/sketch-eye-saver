# Controls the eye saver of the current user. EYE_SAVER_SHELL is the
# directory of the QML files; package.nix sets it.

usage() {
  cat <<EOF
Usage: eye-saver COMMAND

Commands:
  start              Start a break now.
  skip               End the break, or skip the next break.
  snooze [MINUTES]   Take the break in MINUTES minutes (default 5).
  pause [MINUTES]    Pause for MINUTES minutes, or until "resume".
  resume             End a pause.
  status [--json]    Show the state. --json gives a stable format for programs.
  run                Run the eye saver. The user service does this.

Settings: ${XDG_CONFIG_HOME:-~/.config}/sketch/eye-saver.json
EOF
}

settings_version=1

# Prints the answer of the running eye saver, or fails without output.
ipc() {
  local answer
  answer=$(quickshell ipc --path "$EYE_SAVER_SHELL" --any-display --newest call eyesaver "$@" 2>/dev/null) || return 1
  if [[ -n $answer ]]; then
    printf '%s\n' "$answer"
  fi
}

call() {
  if ! ipc "$@"; then
    echo "eye-saver: the eye saver is not running" >&2
    exit 1
  fi
}

command=${1:-}
shift || true

case $command in
  start | skip | resume)
    [[ $# -eq 0 ]] || { usage >&2; exit 2; }
    call "$command"
    ;;
  snooze | pause)
    if [[ $# -gt 1 || ($# -eq 1 && ! $1 =~ ^[1-9][0-9]{0,4}$) ]]; then
      echo "eye-saver: MINUTES must be a whole number from 1 to 99999" >&2
      exit 2
    fi
    call "$command" "${1:-0}"
    ;;
  status)
    case ${1:-} in
      "") call status ;;
      --json)
        if ! ipc statusJson; then
          printf '{"running":false,"settingsVersion":%d}\n' "$settings_version"
        fi
        ;;
      *) usage >&2; exit 2 ;;
    esac
    ;;
  run)
    [[ $# -eq 0 ]] || { usage >&2; exit 2; }
    export EYE_SAVER_CHIME=${EYE_SAVER_CHIME-$EYE_SAVER_DEFAULT_CHIME}
    exec quickshell --path "$EYE_SAVER_SHELL" --no-duplicate
    ;;
  -h | --help | help)
    usage
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
