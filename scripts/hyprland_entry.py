"""Edit only Valora's include lines in an existing Hyprland profile."""
from pathlib import Path
import re
import stat
import sys
import tempfile


def include_lines(path: Path, name: str) -> tuple[bytes, ...]:
    if not re.fullmatch(r"[a-z][a-z0-9_-]+", name):
        raise ValueError("Invalid Hyprland integration name")
    if path.name == "hyprland.lua":
        return (
            f"-- {name.capitalize()} shell integration (managed by install-{name}.sh)".encode(),
            f'require("{name}")'.encode(),
            f"require('{name}')".encode(),
        )
    if path.name != "hyprland.conf":
        raise ValueError("Unrecognized Hyprland entry point")
    return (
        f"# {name.capitalize()} shell".encode(),
        f"source = ~/.config/hypr/{name}.conf".encode(),
        f"source = ./{name}.conf".encode(),
        f"source = ~/.config/hypr/{name}-autostart.conf".encode(),
    )


def entry_content(path: Path, original: bytes, *, install: bool, previous: str = "") -> bytes:
    lines = include_lines(path, "valora")
    managed = set(lines)
    if previous:
        managed.update(include_lines(path, previous))
    # Preserve user bytes, including CRLF, indentation, trailing spaces and
    # non-UTF8 comments. Only complete lines owned by Valora are removable.
    keep = b"".join(line for line in original.splitlines(True) if line.strip() not in managed)
    if not install:
        return keep
    newline = b"\r\n" if b"\r\n" in original else b"\n"
    if keep and not keep.endswith(b"\n"):
        keep += newline
    custom = path.parent != Path.home() / ".config/hypr"
    include = lines[2] if custom and path.suffix == ".conf" else lines[1]
    return keep + lines[0] + newline + include + newline


def replace_if_changed(path: Path, original: bytes | None, content: bytes) -> bool:
    # Hyprland watches these files. Rewriting identical bytes may reconfigure
    # a monitor even when its mode has not changed.
    if original == content:
        return False
    target = path.resolve(strict=True) if path.is_symlink() else path
    mode = stat.S_IMODE(target.stat().st_mode) if original is not None else 0o600
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as handle:
        temporary = Path(handle.name)
        try:
            handle.write(content)
            handle.close()
            temporary.chmod(mode)
            current = target.read_bytes() if target.exists() else None
            if current != original:
                raise RuntimeError(f"Hyprland config changed during setup, retry: {path}")
            temporary.replace(target)
        finally:
            temporary.unlink(missing_ok=True)
    return True


def install_entry(path: Path, previous: str) -> None:
    original = path.read_bytes() if path.exists() else None
    content = entry_content(path, original or b"", install=True, previous=previous)
    replace_if_changed(path, original, content)


if __name__ == "__main__":
    try:
        install_entry(Path(sys.argv[1]), sys.argv[2])
    except (OSError, RuntimeError, ValueError) as error:
        raise SystemExit(f"[Valora] {error}") from error
