#!/usr/bin/env bash
# Rebuild with the developer's Qt. End users only need the committed QSB files.
set -euo pipefail
cd "$(dirname "$0")/../modules/valora/shaders"

case ${1:---check} in
  --check|--write) mode=${1:---check} ;;
  *) echo "Usage: $0 [--check|--write]" >&2; exit 2 ;;
esac
baker=${QSB:-}
for tool in "$baker" qsb qsb6 /usr/lib/qt6/bin/qsb; do
  if [[ -n "$tool" ]] && command -v "$tool" >/dev/null; then
    baker=$tool
    break
  fi
done
if [[ -z "$baker" ]]; then
  echo 'Install qt6-shadertools or set QSB to the path of Qt Shader Baker.' >&2
  exit 1
fi
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
for source in *.frag; do
  "$baker" --qt6 --qsbversion 64 -o "$work/$source.qsb" "$source"
  if [[ $mode == --write ]]; then
    cp "$work/$source.qsb" "$source.qsb"
  fi
  # Different Qt releases can serialize equivalent shaders differently.
  # Compare the inputs consumed by Qt and verify the deployed backends.
  cp "$source.qsb" "$work/packaged.qsb"
  for file in "$work/packaged.qsb" "$work/$source.qsb"; do
    "$baker" -d "$file" > "$file.dump.tmp" 2>/dev/null
    for target in 'SPIR-V' 'GLSL 100 es' 'GLSL 120' 'GLSL 150' HLSL MSL; do
      grep -F "$target" "$file.dump.tmp" >/dev/null || { echo "$file lacks $target" >&2; exit 1; }
    done
  done
  python3 - "$work/packaged.qsb.dump.tmp" "$work/$source.qsb.dump.tmp" <<'PY'
import json
from pathlib import Path
import sys

def layout(name):
    reflection = Path(name).read_text().split("Reflection info:", 1)[1].lstrip()
    info, _ = json.JSONDecoder().raw_decode(reflection)
    return {key: info.get(key) for key in ("combinedImageSamplers", "uniformBlocks", "inputs", "outputs")}

if layout(sys.argv[1]) != layout(sys.argv[2]):
    raise SystemExit(f"Shader layout differs for {sys.argv[1]}. Rebuild QSB with --write.")
PY
  echo "Validated $source"
done
