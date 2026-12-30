#!/usr/bin/env bash
# Sourced by the guided and direct installers. Keep a single choice of profile,
# greeter and startup behavior through dependency setup and activation.
valora_setup_options() {
  local caller="$1" runtime="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/valora"
  shift
  ASSUME_YES=0
  PROFILE=""
  INSTALL_DEPS=1
  INSTALL_LOGIN_THEME=""
  START_AFTER_INSTALL=1
  MIGRATE_LEGACY=0
  while (($#)); do
    case "$caller:$1" in
      guided:--yes|guided:-y) ASSUME_YES=1 ;;
      direct:--deps) INSTALL_DEPS=1 ;;
      direct:--no-deps) INSTALL_DEPS=0 ;;
      *:--minimal|*:--full) PROFILE="${1#--}" ;;
      *:--login-theme) INSTALL_LOGIN_THEME=1 ;;
      *:--no-login-theme) INSTALL_LOGIN_THEME=0 ;;
      *:--no-start) START_AFTER_INSTALL=0 ;;
      *:--migrate-legacy) MIGRATE_LEGACY=1 ;;
      *:-h|*:--help) usage; exit 0 ;;
      *) printf '[Valora] Unknown installer option: %s\n' "$1" >&2; usage >&2; return 2 ;;
    esac
    shift
  done

  if [[ -z "$PROFILE" ]]; then
    PROFILE="$(VALORA_RUNTIME="$runtime" bash "$ROOT/scripts/install-deps.sh" --profile)" || return 1
  fi
  if [[ -z "$INSTALL_LOGIN_THEME" ]]; then
    INSTALL_LOGIN_THEME=0
    if [[ "$PROFILE" == full && ! -e "$runtime/shell.qml" ]]; then
      INSTALL_LOGIN_THEME=1
    fi
  fi
}

valora_activation_options() {
  activation_args=(--no-deps "--$PROFILE")
  if ((INSTALL_LOGIN_THEME)); then
    activation_args+=(--login-theme)
  else
    activation_args+=(--no-login-theme)
  fi
  ((START_AFTER_INSTALL)) || activation_args+=(--no-start)
  ((MIGRATE_LEGACY == 0)) || activation_args+=(--migrate-legacy)
}
