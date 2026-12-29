#!/usr/bin/env python3
"""Exercise the actual core-profile poster command and its Freedesktop cache."""

import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import struct
import subprocess
import sys
import tempfile
from unittest.mock import patch

scripts = Path(__file__).resolve().parents[1] / "scripts"
generator = scripts / "thumbnails" / "thumbgen.py"
sys.path.insert(0, str(scripts))
from thumbnails.thumbgen import wallpaper_still


def request(*paths, path=None, expected=0):
    env = os.environ.copy()
    if path is not None:
        env["PATH"] = str(path)
    # No site packages. The core profile must not require Pillow.
    result = subprocess.run(
        [sys.executable, "-S", str(generator), "--posters", *paths],
        env=env, text=True, capture_output=True, timeout=16,
    )
    assert result.returncode == expected, (result.stderr, result.stdout)
    assert not result.stderr, result.stderr
    records = [json.loads(line) for line in result.stdout.splitlines()]
    assert [r["source"] for r in records] == list(map(str, paths))
    return records


def render(path, size):
    subprocess.run([
        "ffmpeg", "-nostdin", "-loglevel", "error", "-f", "lavfi",
        "-i", f"testsrc2=size={size}:rate=6:duration=0.5",
        "-c:v", "mpeg4", "-threads", "1", "-y", str(path),
    ], check=True, timeout=12)


def check(directory):
    root = Path(directory)
    cache = root / "cache # %"
    os.environ["XDG_CACHE_HOME"] = str(cache)
    missing = root / "empty-path"
    missing.mkdir()
    folder = root / 'Мои обои "$USER" 100%'
    folder.mkdir()
    alias = root / "alias"
    alias.symlink_to(folder)
    source = folder / "Клип '№1' # %20 ?\nстрока\t2.mp4"
    source.write_bytes(b"fixture")
    link = alias / source.name
    assert request(link, path=missing, expected=1)[0] == {
        "source": str(link), "poster": "", "invalid": False,
    }
    assert not cache.exists()
    if not shutil.which("ffmpeg"):
        print("test-video-posters: missing decoder path passed, FFmpeg integration skipped")
        return

    render(source, "270x720")
    broken = folder / "bad.mp4"
    broken.write_bytes(b"not a clip")
    other = folder / "untouched.mp4"
    other.symlink_to(source)
    unread = folder / "unrequested.mp4"
    shutil.copyfile(source, unread)
    first, bad, duplicate = request(link, broken, other, expected=1)
    assert bad["invalid"] and not bad["poster"]
    assert not first["invalid"] and first["poster"] == duplicate["poster"]
    digest = hashlib.md5(source.resolve().as_uri().encode(), usedforsecurity=False).hexdigest()
    poster = cache / "thumbnails" / "x-large" / (digest + ".png")
    assert str(poster) == first["poster"]
    assert list(cache.rglob("*.png")) == [poster], "scanned unrelated files"
    assert stat.S_IMODE(poster.stat().st_mode) == 0o600
    raw = poster.read_bytes()
    assert struct.unpack_from(">II", raw, 16) == (192, 512)
    assert b"Thumb::URI\0" + source.resolve().as_uri().encode() in raw
    assert b"Thumb::MTime\0" + str(int(source.stat().st_mtime)).encode() in raw

    # Restarting the process, following another symlink and sampling colors
    # should reuse exactly one cached frame, even without the CLI on PATH.
    stamp = poster.stat().st_mtime_ns
    assert request(source, path=missing)[0]["poster"] == str(poster)
    with patch("thumbnails.thumbgen.video_frame", side_effect=AssertionError("decoded twice")):
        assert wallpaper_still(link) == poster
    assert poster.stat().st_mtime_ns == stamp

    # A same-size edit within the same second must not return a stale frame.
    when = source.stat().st_mtime_ns ^ 1
    os.utime(source, ns=(when, when))
    assert not request(link, path=missing, expected=1)[0]["poster"]
    assert request(link)[0]["poster"] == str(poster)
    assert str(when).encode() in poster.read_bytes()
    poster.write_bytes(b"")
    assert request(link)[0]["poster"] == str(poster) and poster.stat().st_size
    render(source, "160x90")
    request(link)
    assert struct.unpack_from(">II", poster.read_bytes(), 16) == (160, 90)
    assert not list(poster.parent.glob("tmp*"))
    print("test-video-posters: no Pillow, short clips, bounded size, links, cache and corrupt input passed")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as work:
        check(work)
