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
  scripts/install-deps.sh [--minimal|--full|--capture|--appearance|--effects|--development] [--check|--print|--missing|--plan|--preflight] [--yes]

Modes:
  --minimal   Core shell and its default shortcuts, including screen capture.
  --full      Install core and desktop features. The default follows your installed profile.

  --capture   Only screen capture, clipboard, selection and recording tools.
  --appearance  Optional Qt and GTK theme providers.
  --effects   Optional Qt Lottie and Canvas Painter modules.
  --development  Shader compiler and editor, never installed by default.
  --login-theme  Include SDDM when requested by the installer.

Actions:
  --plan      Print group, selected provider and installation status separated by tabs.
  --preflight Print missing packages only after checking the proposed pacman transaction.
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
    --plan) ACTION="plan" ;;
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

# Resolve every requirement against a single snapshot. A failed local
# database query must not look like a machine with no installed packages.
requirements=()
groups=()
declare -A known=()
add_manifest() {
  local group="$1" data requirement
  case "$group" in
    capture) data="$(python3 "$ROOT/scripts/runtime-tools.py" --packages)" || return 1 ;;
    login) data=sddm ;;
    *) data="$(read_manifest "$MANIFEST_DIR/$group.txt")" || return 1 ;;
  esac
  while read -r requirement; do
    if [[ ! "$requirement" =~ ^[a-z0-9][a-z0-9@._+-]*(\|[a-z0-9][a-z0-9@._+-]*)*$ ]]; then
      printf '[Valora] Invalid requirement in %s: %s\n' "$group" "$requirement" >&2
      return 1
    fi
    if [[ -z "${known[$requirement]:-}" ]]; then
      known["$requirement"]=1
      requirements+=("$requirement")
      groups+=("$group")
    fi
  done <<< "$data"
}

case "$MODE" in
  minimal) add_manifest required ;;
  full) add_manifest required; add_manifest features ;;
  *) add_manifest "$MODE" ;;
esac
if ((LOGIN_THEME)); then add_manifest login; fi

resolve_packages() {
  local snapshot name requirement provider
  local -a providers=()
  local -A installed=()
  snapshot="$(pacman -Qq)" || {
    echo '[Valora] Could not query the installed package database. No packages installed.' >&2
    return 1
  }
  while read -r name; do
    [[ -z "$name" ]] || installed["$name"]=1
  done <<< "$snapshot"
  resolved=()
  status=()
  missing=()
  install_packages=()
  for requirement in "${requirements[@]}"; do
    IFS='|' read -r -a providers <<< "$requirement"
    for provider in "${providers[@]}"; do
      if [[ -n "${installed[$provider]:-}" ]]; then
        resolved+=("$provider")
        status+=(installed)
        continue 2
      fi
    done
    resolved+=("${providers[0]}")
    status+=(missing)
    install_packages+=("${providers[0]}")
    missing+=("${requirement//|/ or }")
  done
}
resolve_packages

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
      mesa|mesa-*|nvidia*|linux*-nvidia*|vulkan-radeon*|vulkan-intel*|vulkan-nouveau*|\
      amdvlk|amdvlk-*|vulkan-amdgpu-pro*|xf86-video-*)
        printf '[Valora] Would change a GPU package (%s). No packages installed. Review this separately.\n' "$name" >&2
        return 1 ;;
    esac
  done <<< "$plan"
}

case "$ACTION" in
  plan)
    for i in "${!resolved[@]}"; do
      printf '%s\t%s\t%s\n' "${groups[i]}" "${resolved[i]}" "${status[i]}"
    done
    exit 0 ;;
  print)
    printf '%s\n' "${resolved[@]}"
    exit 0 ;;
  missing|preflight)
    if ((${#install_packages[@]})); then
      if [[ "$ACTION" == preflight ]]; then check_transaction "${install_packages[@]}"; fi
      printf '%s\n' "${install_packages[@]}"
    fi
    exit 0 ;;
  check)
    if ((${#missing[@]} == 0)); then
      echo "[Valora] All $MODE dependency requirements are satisfied."
      exit 0
    fi
    echo "[Valora] Missing $MODE requirements:"
    printf '  - %s\n' "${missing[@]}"
    exit 1 ;;
  install)
    if ((${#install_packages[@]})); then
      check_transaction "${install_packages[@]}"
    fi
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

    if ((${#install_packages[@]})); then
      resolve_packages
      if ((${#missing[@]})); then
        printf '[Valora] Dependency verification failed for:\n' >&2
        printf '  - %s\n' "${missing[@]}" >&2
        exit 1
      fi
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
