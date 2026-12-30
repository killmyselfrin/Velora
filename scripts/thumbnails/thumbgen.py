#!/usr/bin/env python3
"""Local wallpaper stills shared by the picker, lock screen and color samplers.

The picker supplies explicit paths. Only the standalone directory command
scans a folder or uses the optional Pillow image thumbnailer.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib
from pathlib import Path

SIZE_MAP = {"normal": 128, "large": 256, "x-large": 512, "xx-large": 1024}
IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".webp", ".avif", ".bmp", ".gif", ".tif", ".tiff", ".svg"}
VIDEO_SUFFIXES = {".mp4", ".webm", ".mkv", ".mov", ".avi", ".m4v"}
PNG = b"\x89PNG\r\n\x1a\n"
END = b"\x00\x00\x00\x00IEND\xaeB\x60\x82"


def thumbnail_path(source: Path, size_name: str) -> Path:
    # Desktop thumbnail keys use the canonical file URI, including for links.
    uri = source.resolve().as_uri()
    digest = hashlib.md5(uri.encode("ascii"), usedforsecurity=False).hexdigest()
    root = Path(os.environ.get("XDG_CACHE_HOME", ""))
    if not root.is_absolute():
        root = Path.home() / ".cache"
    return root / "thumbnails" / size_name / f"{digest}.png"


def metadata(source: Path) -> bytes:
    info = source.stat()
    fields = {
        "Thumb::URI": source.resolve().as_uri(),
        "Thumb::MTime": str(info.st_mtime_ns // 1_000_000_000),
        "Thumb::Size": str(info.st_size),
        "Valora::MTimeNS": str(info.st_mtime_ns),
        "Software": "Valora",
    }
    # Insert standard PNG text chunks before IEND without re-encoding a video
    # frame or depending on Pillow in the core profile.
    chunks = bytearray()
    for key, value in fields.items():
        data = f"{key}\0{value}".encode("ascii")
        chunks += struct.pack(">I", len(data)) + b"tEXt" + data
        chunks += struct.pack(">I", zlib.crc32(b"tEXt" + data))
    return bytes(chunks)


def cached(target: Path, tags: bytes) -> bool:
    try:
        if target.is_symlink():
            return False
        with target.open("rb") as stream:
            if stream.read(len(PNG)) != PNG:
                return False
            stream.seek(-len(tags) - len(END), os.SEEK_END)
            return stream.read() == tags + END
    except OSError:
        return False


class InvalidVideo(ValueError):
    """FFmpeg found no decodable stream. Missing tools and I/O errors differ."""


def video_frame(source: Path, size: int) -> bytes:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("Install ffmpeg for video wallpaper previews")
    # Prefer a frame after the opening fade. Tiny loops may be shorter than
    # one second. A stalled or invalid decoder must not block later requests.
    for second in ("5", "1", "0"):
        command = [
            ffmpeg, "-nostdin", "-hide_banner", "-loglevel", "error",
            "-protocol_whitelist", "file,pipe", "-threads", "1",
            "-ss", second, "-i", str(source.absolute()), "-map", "0:v:0",
            "-frames:v", "1", "-an", "-sn", "-filter_threads", "1",
            "-vf", f"scale='min({size},iw)':'min({size},ih)':force_original_aspect_ratio=decrease",
            "-threads", "1", "-f", "image2pipe", "-vcodec", "png", "pipe:1",
        ]
        try:
            result = subprocess.run(command, stdout=subprocess.PIPE,
                                    stderr=subprocess.DEVNULL, timeout=6)
        except subprocess.TimeoutExpired as exc:
            raise RuntimeError("Video wallpaper preview timed out") from exc
        if result.returncode == 0 and result.stdout.startswith(PNG) and result.stdout.endswith(END):
            return result.stdout
        if result.returncode:
            break
    raise InvalidVideo("Cannot decode a video wallpaper frame")


def image_frame(source: Path, size: int) -> bytes:
    from io import BytesIO
    try:
        from PIL import Image
    except ImportError as exc:
        raise RuntimeError("Install python-pillow for image thumbnails") from exc
    with Image.open(source) as image:
        image.thumbnail((size, size), Image.Resampling.LANCZOS)
        buffer = BytesIO()
        image.convert("RGBA").save(buffer, format="PNG")
        return buffer.getvalue()


def thumbnail(source: Path, size_name: str = "x-large", *, images: bool = False) -> Path:
    if not source.is_file():
        raise ValueError("Missing wallpaper file")
    suffix = source.suffix.lower()
    if suffix not in VIDEO_SUFFIXES and not (images and suffix in IMAGE_SUFFIXES):
        raise ValueError("Unsupported wallpaper format")
    target = thumbnail_path(source, size_name)
    tags = metadata(source)
    if cached(target, tags):
        return target

    render = video_frame if suffix in VIDEO_SUFFIXES else image_frame
    frame = render(source, SIZE_MAP[size_name])
    if metadata(source) != tags:
        raise RuntimeError("Wallpaper changed while reading")
    target.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as pending:
        temporary = Path(pending.name)
        try:
            pending.write(frame[:-len(END)])
            pending.write(tags + END)
            pending.close()
            os.replace(temporary, target)
        finally:
            temporary.unlink(missing_ok=True)
    return target


def wallpaper_still(source: Path) -> Path:
    if source.suffix.lower() in VIDEO_SUFFIXES:
        return thumbnail(source)
    if source.stat().st_size > 200_000_000:
        raise RuntimeError("Wallpaper image exceeds the 200 MB sampling limit")
    return source


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Valora/Freedesktop thumbnails")
    inputs = parser.add_mutually_exclusive_group(required=True)
    inputs.add_argument("--posters", nargs="+", type=Path, help="Local video paths, JSON lines out")
    inputs.add_argument("-d", "--img_dirs", "--directory", dest="directories", action="append", type=Path)
    parser.add_argument("-s", "--size", choices=SIZE_MAP)
    parser.add_argument("-w", "--workers", type=int, default=1, help=argparse.SUPPRESS)
    parser.add_argument("-i", "--only_images", action="store_true")
    parser.add_argument("-r", "--recursive", action="store_true")
    parser.add_argument("--machine_progress", action="store_true")
    args = parser.parse_args()
    size = args.size or ("x-large" if args.posters else "normal")
    files = args.posters or []
    for directory in args.directories or []:
        directory = directory.expanduser()
        if not directory.is_dir():
            parser.error(f"{directory} is not a directory")
        formats = IMAGE_SUFFIXES if args.only_images else IMAGE_SUFFIXES | VIDEO_SUFFIXES
        files.extend(p for p in directory.glob("**/*" if args.recursive else "*")
                     if p.suffix.lower() in formats and p.is_file())

    failures = 0
    for index, source in enumerate(files, 1):
        invalid = False
        try:
            poster = thumbnail(source, size, images=not args.posters)
        except (OSError, RuntimeError, ValueError) as error:
            invalid = isinstance(error, InvalidVideo)
            poster = None
            failures += 1
            if not args.posters:
                print(f"[Valora] {error}", file=sys.stderr)
        if args.posters:
            print(json.dumps({"source": str(source), "poster": str(poster or ""), "invalid": invalid}), flush=True)
        elif args.machine_progress:
            print(f"PROGRESS {index}/{len(files)} FILE {source}", flush=True)
            if poster:
                print(f"THUMBNAIL {source}\t{poster}", flush=True)
    if not args.posters and not args.machine_progress:
        print(f"Valora thumbnails: {len(files) - failures}/{len(files)} processed")
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
