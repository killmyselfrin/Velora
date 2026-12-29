#!/usr/bin/env python3
"""Route installed Valora UI strings through the runtime locale singleton.

The source tree keeps qsTr() for tooling and translation-key extraction. The
installed Quickshell payload is rewritten after staging so language changes can
be applied from JSON catalogs without requiring a compiled Qt translator.

Unlike the original bridge, this pass is recursive: services and other native
Valora submodules can expose user-facing strings too. They resolve translation
through the low-level config-module ValoraLocale singleton, which avoids a
services -> parent Valora module dependency cycle.
"""

from __future__ import annotations

import json
import os
import tempfile
import pathlib
import re
import sys
from urllib.parse import unquote, urlparse

CALL = re.compile(r"\bqsTr\(")
CONFIG_IMPORT = "import qs.modules.valora.config"
SKIPPED_OUTSIDE_RUNTIME = 4
SKIP_NAMES = {"ValoraLocale.qml"}


def normalize_path(value: str) -> pathlib.Path:
    text = str(value).strip()
    if text.startswith("file://"):
        text = unquote(urlparse(text).path)
    return pathlib.Path(text).expanduser().resolve()


def expected_runtime() -> pathlib.Path:
    config_home = pathlib.Path(
        os.environ.get("XDG_CONFIG_HOME", pathlib.Path.home() / ".config")
    ).expanduser().resolve()
    return (config_home / "quickshell" / "valora").resolve()


def ensure_config_import(text: str) -> str:
    if CONFIG_IMPORT in text:
        return text

    lines = text.splitlines()
    last_import = -1
    for index, line in enumerate(lines):
        if line.strip().startswith("import "):
            last_import = index

    if last_import >= 0:
        lines.insert(last_import + 1, CONFIG_IMPORT)
    else:
        insertion = 0
        while insertion < len(lines) and (
            lines[insertion].strip().startswith("pragma ")
            or lines[insertion].strip() == ""
        ):
            insertion += 1
        lines.insert(insertion, CONFIG_IMPORT)

    trailing_newline = text.endswith("\n")
    updated = "\n".join(lines)
    return updated + ("\n" if trailing_newline else "")


def replace(path: pathlib.Path, text: str) -> None:
    with tempfile.NamedTemporaryFile("w", dir=path.parent, encoding="utf-8", delete=False) as handle:
        handle.write(text)
    staged = pathlib.Path(handle.name)
    try:
        staged.chmod(path.stat().st_mode & 0o777)
        staged.replace(path)
    finally:
        staged.unlink(missing_ok=True)


def merge_catalogs(directory: pathlib.Path) -> None:
    """Match the audited precedence without opening every fragment in Quickshell."""
    base = directory / "ru_RU.json"
    files = sorted((directory / "valora").glob("ru_RU*.json"))
    if not files:
        raise ValueError(f"No Valora translations under {directory}")
    translations = {}
    seen = set()
    for path in [base, *files]:
        catalog = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(catalog, dict) or not all(isinstance(v, str) for v in catalog.values()):
            raise ValueError(f"Invalid translation catalog: {path.name}")
        if path != base:
            if seen.intersection(catalog):
                raise ValueError(f"Duplicate Valora translations: {path.name}")
            seen.update(catalog)
        translations.update(catalog)
    replace(base, json.dumps(translations, ensure_ascii=False, indent=2) + "\n")


def localize(path: pathlib.Path) -> bool:
    text = path.read_text(encoding="utf-8")
    if "qsTr(" not in text or path.name in SKIP_NAMES:
        return False

    updated = CALL.sub("ValoraLocale.tr(", text)
    updated = ensure_config_import(updated)
    if updated == text:
        return False
    replace(path, updated)
    return True


def main() -> int:
    staged = sys.argv[1:2] == ["--stage"]
    if len(sys.argv) != (3 if staged else 2):
        print("usage: localize-runtime.py [--stage] RUNTIME", file=sys.stderr)
        return 2

    runtime = normalize_path(sys.argv[-1])
    expected = expected_runtime()
    if (runtime != expected and not staged) or any(
        (runtime / name).exists() for name in (".git", "install.sh", "install-valora.sh")
    ):
        print(f"[Valora] Runtime localization skipped outside installed runtime: {runtime}")
        return SKIPPED_OUTSIDE_RUNTIME

    module = runtime / "modules" / "valora"
    if not module.is_dir() or not (runtime / "shell.qml").is_file():
        print(f"missing installed Valora runtime: {runtime}", file=sys.stderr)
        return 1

    for tree in (runtime / "modules", runtime / "translations"):
        if tree.is_symlink() or any(path.is_symlink() for path in tree.rglob("*")):
            print(f"Refusing a redirected localization input: {tree}", file=sys.stderr)
            return 1
    merge_catalogs(runtime / "translations")

    changed = 0
    scanned = 0
    for path in sorted(module.rglob("*.qml")):
        scanned += 1
        changed += int(localize(path))

    print(f"[Valora] Localized runtime QML graph: {changed} changed / {scanned} scanned")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
