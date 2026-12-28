#!/usr/bin/env bash
# Called with argv by the Valora selector. Never run a compositor selection
# command here: the user has already confirmed a specific region or output.
set -euo pipefail
umask 077

[[ $# == 3 && ( $1 == clipboard || $1 == save ) ]] || exit 2
case "$2" in
  --region) [[ $3 =~ ^-?[0-9]+,-?[0-9]+\ [1-9][0-9]*x[1-9][0-9]*$ ]] || exit 2
            target=(-g "$3") ;;
  --output) [[ -n $3 ]] || exit 2
            target=(-o "$3") ;;
  *) exit 2 ;;
esac
command -v grim >/dev/null || exit 3
if [[ $1 == save ]]; then
  pictures="$(xdg-user-dir PICTURES 2>/dev/null || true)"
  # With no user-dirs.dirs file xdg-user-dir reports HOME, unlike Qt.
  if [[ $pictures != /* || ${pictures%/} == ${HOME%/} ]]; then pictures="$HOME/Pictures"; fi
  dir="${pictures%/}/Screenshots"
  mkdir -p -- "$dir" || exit 5
else
  dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}"
fi

# Finish the PNG before taking clipboard ownership. A failed grab must
# leave the previous clipboard (and any existing saved captures) intact.
file="$(mktemp --suffix=.png -- "$dir/Valora-$(date +%Y%m%d-%H%M%S)-XXXXXX")" || exit 5
trap 'rm -f -- "$file"' EXIT
grim "${target[@]}" "$file" && [[ -s $file ]] || exit 6
if [[ $1 == save ]]; then trap - EXIT; fi
if ! wl-copy --type image/png < "$file"; then
  [[ $1 == save ]] && exit 7
  exit 4
fi
