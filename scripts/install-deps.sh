#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST_DIR="$ROOT/install/arch"
MODE=""
ACTION="install"
ASSUME_YES=0
LOGIN_THEME=0

usage() {
  cat <<'EOF'
Valora dependency installer

Usage:
  scripts/install-deps.sh [--minimal|--full|--capture|--appearance|--effects|--development] [--check|--print|--missing] [--yes]

Modes:
  --minimal   Core shell and its default shortcuts, including screen capture.
  --full      Install core and desktop features. The default follows your installed profile.

  --capture   Only screen capture, clipboard, selection and recording tools.
  --appearance  Optional Qt and GTK theme providers.
  --effects   Optional Qt Lottie and Canvas Painter modules.
  --development  Shader compiler and editor, never installed by default.
  --login-theme  Include SDDM when requested by the installer.

Actions:
  --profile   Print the selected profile without querying pacman.
  --check     Report missing requirements without installing anything.
  --print     Print the currently resolved provider for each requirement.
  --missing   Print only preferred package names that are currently missing.
  --yes       Pass --noconfirm to pacman. Intended for an already-confirmed parent installer.
  -h, --help  Show this help.

Manifest syntax:
  package-a
  package-a|package-b

For an alternative requirement, any already-installed provider satisfies it.
If none is installed, the first provider is the preferred official-repository
package installed by Valora.

This installer uses only Valora-owned manifests and the distribution package
manager. It never clones or executes another shell repository and never changes
GPU drivers.
EOF
}

while (($#)); do
  case "$1" in
    --minimal) MODE="minimal" ;;
    --full|--capture|--appearance|--effects|--development) MODE="${1#--}" ;;
    --login-theme) LOGIN_THEME=1 ;;
    --profile) ACTION="profile" ;;
    --preflight) ACTION="preflight" ;;
    --check) ACTION="check" ;;
    --print) ACTION="print" ;;
    --missing) ACTION="missing" ;;
    --yes) ASSUME_YES=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[Valora] Unknown dependency option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if [[ -z "$MODE" ]]; then
  runtime="${VALORA_RUNTIME:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/valora}"
  MODE=full
  if [[ -f "$runtime/DEPENDENCY_PROFILE" ]]; then
    MODE=$(<"$runtime/DEPENDENCY_PROFILE")
    case "$MODE" in
      minimal|full) ;;
      *) echo '[Valora] Unknown dependency profile. Select --minimal or --full.' >&2; exit 1 ;;
    esac
  fi
fi
if [[ "$ACTION" == profile ]]; then printf '%s\n' "$MODE"; exit 0; fi

if [[ ${EUID:-$(id -u)} -eq 0 && "$ACTION" == "install" ]]; then
  echo '[Valora] Do not run this installer as root; sudo is requested by pacman.' >&2
  exit 1
fi

[[ -f /etc/os-release ]] || { echo '[Valora] /etc/os-release not found.' >&2; exit 1; }
# shellcheck disable=SC1091
source /etc/os-release
case " ${ID:-} ${ID_LIKE:-} " in
  *' arch '*|*' cachyos '*|*' endeavouros '*) ;;
  *)
    echo '[Valora] The standalone dependency installer currently supports Arch-based systems.' >&2
    echo "Detected: ID=${ID:-unknown} ID_LIKE=${ID_LIKE:-unknown}" >&2
    exit 1
    ;;
esac

command -v pacman >/dev/null 2>&1 || { echo '[Valora] pacman not found.' >&2; exit 1; }

read_manifest() {
  local file="$1"
  [[ -f "$file" ]] || { echo "[Valora] Missing manifest: $file" >&2; exit 1; }
  sed -E 's/[[:space:]]*#.*$//' "$file" | awk 'NF { print $1 }'
}

preferred_provider() {
  local requirement="$1"
  printf '%s\n' "${requirement%%|*}"
}

installed_provider() {
  local requirement="$1"
  local provider
  local -a providers=()
  IFS='|' read -r -a providers <<< "$requirement"

  for provider in "${providers[@]}"; do
    if pacman -Qq "$provider" >/dev/null 2>&1; then
      printf '%s\n' "$provider"
      return 0
    fi
  done
  return 1
}

requirement_label() {
  local requirement="$1"
  printf '%s\n' "${requirement//|/ or }"
}

# Resolve a profile in a checked subshell. A missing manifest must not be
# mistaken for an empty list (mapfile with process substitution masks errors).
profile() {
  case "$MODE" in
    minimal) read_manifest "$MANIFEST_DIR/required.txt" ;;
    full) read_manifest "$MANIFEST_DIR/required.txt"; read_manifest "$MANIFEST_DIR/features.txt" ;;
    capture) python3 "$ROOT/scripts/runtime-tools.py" --packages ;;
    appearance|effects|development) read_manifest "$MANIFEST_DIR/$MODE.txt" ;;
  esac
  if ((LOGIN_THEME)); then printf '%s\n' sddm; fi
}
resolved="$(profile | awk '!seen[$0]++')"
[[ -n "$resolved" ]] || { echo "[Valora] Empty dependency profile: $MODE" >&2; exit 1; }
mapfile -t requirements <<< "$resolved"

# Inspect the actual transaction (including providers pulled in by pacman).
# Never refresh the database, perform a system upgrade or change GPU drivers.
check_transaction() {
  local plan name
  plan="$(pacman -Sp --needed --print-format '%n' -- "$@")" || {
    echo '[Valora] Could not resolve the package transaction. Check the Arch mirrors and installed package versions.' >&2
    return 1
  }
  while read -r name; do
    case "${name#lib32-}" in
      mesa|mesa-*|nvidia|nvidia-*|nvidia[0-9]*|vulkan-radeon|vulkan-intel|vulkan-nouveau|xf86-video-*)
        printf '[Valora] Would change a GPU package (%s). No packages installed. Review this separately.\n' "$name" >&2
        return 1 ;;
    esac
  done <<< "$plan"
}

case "$ACTION" in
  print)
    for requirement in "${requirements[@]}"; do
      if provider="$(installed_provider "$requirement")"; then
        printf '%s\n' "$provider"
      else
        preferred_provider "$requirement"
      fi
    done
    exit 0
    ;;

  missing)
    for requirement in "${requirements[@]}"; do
      installed_provider "$requirement" >/dev/null || preferred_provider "$requirement"
    done
    exit 0
    ;;

  check)
    missing=()
    for requirement in "${requirements[@]}"; do
      installed_provider "$requirement" >/dev/null || missing+=("$requirement")
    done

    if ((${#missing[@]} == 0)); then
      echo "[Valora] All $MODE dependency requirements are satisfied."
      exit 0
    fi

    echo "[Valora] Missing $MODE requirements:"
    for requirement in "${missing[@]}"; do
      printf '  - %s\n' "$(requirement_label "$requirement")"
    done
    exit 1
    ;;

  install|preflight)
    missing=()
    install_packages=()

    for requirement in "${requirements[@]}"; do
      if ! installed_provider "$requirement" >/dev/null; then
        missing+=("$requirement")
        install_packages+=("$(preferred_provider "$requirement")")
      fi
    done

    if ((${#install_packages[@]})); then
      check_transaction "${install_packages[@]}"
    fi
    if [[ "$ACTION" == preflight ]]; then exit 0; fi
    echo "[Valora] Resolving standalone $MODE dependency set (${#requirements[@]} requirements)."
    echo '[Valora] Source: install/arch/*.txt in this repository.'
    echo '[Valora] Existing compatible providers are preserved.'
    echo '[Valora] GPU drivers are not selected or replaced.'

    if ((${#install_packages[@]} == 0)); then
      echo '[Valora] All dependency requirements are already satisfied.'
    else
      echo "[Valora] Installing ${#install_packages[@]} missing package(s):"
      printf '  - %s\n' "${install_packages[@]}"
      pacman_args=(-S --needed)
      if ((ASSUME_YES)); then
        pacman_args+=(--noconfirm)
      fi
      sudo pacman "${pacman_args[@]}" -- "${install_packages[@]}"
    fi

    unresolved=()
    for requirement in "${requirements[@]}"; do
      installed_provider "$requirement" >/dev/null || unresolved+=("$requirement")
    done

    if ((${#unresolved[@]} > 0)); then
      echo '[Valora] Dependency verification failed for:' >&2
      for requirement in "${unresolved[@]}"; do
        printf '  - %s\n' "$(requirement_label "$requirement")" >&2
      done
      exit 1
    fi

    echo
    echo '[Valora] Dependency installation complete.'
    echo '[Valora] Run: valora doctor deps'
    if [[ "$MODE" == capture || "$MODE" == full ]]; then
      python3 "$ROOT/scripts/runtime-tools.py"
    elif [[ "$MODE" == minimal ]]; then
      python3 "$ROOT/scripts/runtime-tools.py" --core
    fi
    ;;
esac
