"""CLI-level Papirus overlay safety and real Qt icon lookup in a disposable profile."""
import configparser
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
from PySide6.QtGui import QGuiApplication, QIcon, QColor

ROOT = Path(__file__).resolve().parents[1]
COLORS = {"violet": "#ad8df4", "blue": "#588bd0", "grey": "#8f9296"}
SIZES = (16, 22, 24, 32, 48, 64)
FOLDERS = ("folder", "folder-desktop", "folder-documents", "folder-download",
           "folder-music", "folder-pictures", "folder-videos")
app = QGuiApplication([])


def svg(path, color):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"><rect width="48" height="48" fill="{color}"/></svg>')


with tempfile.TemporaryDirectory() as temp:
    base = Path(temp)
    home = base / "home"
    home.mkdir()
    user_data = home / ".local/share"
    system_data = base / "package/share"
    papirus = system_data / "icons/Papirus"
    env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(user_data),
               XDG_DATA_DIRS=str(system_data), XDG_CONFIG_HOME=str(home / ".config"), VALORA_RUNTIME=str(ROOT))

    def command(*args):
        return ["bash", str(ROOT / "scripts/valora"), "themed", "--papirus", *args]

    def run(*args, expected=0, override=None):
        result = subprocess.run(command(*args), env=env | (override or {}), capture_output=True, text=True, timeout=8)
        assert result.returncode == expected, (args, result.stderr, result.stdout)
        if expected == 0:
            return {row["color"]: row for row in json.loads(result.stdout)["themes"]}

    assert run("status")["violet"]["available"] is False
    run("export", "violet", expected=1)
    assert not user_data.exists()
    for size in SIZES:
        for folder in FOLDERS:
            location = papirus / f"{size}x{size}/places"
            svg(location / (folder + ".svg"), "#ffffff")
            if size > 16:
                for color, value in COLORS.items():
                    svg(location / ("folder-" + color + folder[len("folder"):] + ".svg"), value)
    svg(papirus / "48x48/places/parent-sample.svg", "#e6758b")
    sections = []
    for size in SIZES:
        sections.append(f"[{size}x{size}/places]\nSize={size}\nType=Fixed\nContext=Places\n")
    (papirus / "index.theme").write_text("[Icon Theme]\nName=Papirus\nDirectories="
        + ",".join(f"{size}x{size}/places" for size in SIZES) + "\n\n" + "\n".join(sections))
    originals = {path: path.read_bytes() for path in papirus.rglob("*") if path.is_file()}
    run("export", "../../etc", expected=1)
    assert not user_data.exists()
    data = run("status")
    assert all(row["state"] == "absent" and row["available"] for row in data.values())
    assert not user_data.exists(), "Status created a user directory"

    # Non-replacing concurrent export; two CLI processes, one immutable result.
    two = [subprocess.Popen(command("export", "violet"), env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True) for _ in range(2)]
    output = [proc.communicate(timeout=10) for proc in two]
    assert sorted(proc.returncode for proc in two) == [0, 1], output
    theme = user_data / "icons/Valora-Papirus-Violet"
    marker = theme / ".valora-papirus.json"
    index = theme / "index.theme"
    parser = configparser.ConfigParser()
    parser.read(index)
    assert parser["Icon Theme"]["Inherits"] == "Papirus"
    assert len(parser["Icon Theme"]["Directories"].split(",")) == 6
    assert run("status")["violet"]["state"] == "managed"
    assert not (home / ".config").exists(), "No GTK/Qt/theme settings should be created"
    for size in SIZES:
        for folder in FOLDERS:
            link = theme / f"{size}x{size}/places" / (folder + ".svg")
            name = folder if size == 16 else "folder-violet" + folder[len("folder"):]
            assert link.is_symlink() and link.readlink() == papirus / f"{size}x{size}/places" / (name + ".svg")
    assert run("export", "blue")["blue"]["state"] == "managed"
    assert all(originals[path] == path.read_bytes() for path in originals)

    # Actual filename lookup, fallback inheritance, and monochrome 16px.
    QIcon.setThemeSearchPaths([str(user_data / "icons"), str(system_data / "icons")])
    QIcon.setThemeName("Valora-Papirus-Violet")
    for name, size, color in [("folder-documents", 48, COLORS["violet"]),
                              ("folder-documents", 16, "#ffffff"),
                              ("parent-sample", 48, "#e6758b")]:
        image = QIcon.fromTheme(name).pixmap(size, size).toImage()
        assert not image.isNull(), name
        assert image.pixelColor(size // 2, size // 2) == QColor(color), (name, image.pixelColor(size // 2, size // 2), color)
    QIcon.setThemeName("Valora-Papirus-Blue")
    image = QIcon.fromTheme("folder").pixmap(48, 48).toImage()
    assert image.pixelColor(24, 24) == QColor(COLORS["blue"])
    QIcon.setThemeName("Papirus")

    # Changes, unrecognized extra files, and redirected dirs are preserved.
    index_original = index.read_bytes()
    index.write_bytes(index_original + b"# user edits\n")
    assert run("status")["violet"]["state"] == "modified"
    run("remove", "violet", expected=1)
    assert index.read_bytes().endswith(b"# user edits\n")
    index.write_bytes(index_original)
    extra = theme / "my-file"
    extra.write_text("keep me")
    run("remove", "violet", expected=1)
    assert extra.read_text() == "keep me"
    extra.unlink()
    link = theme / "48x48/places/folder.svg"
    target = link.readlink()
    link.unlink()
    link.symlink_to(base / "unrelated")
    run("remove", "violet", expected=1)
    assert link.is_symlink()
    link.unlink()
    link.symlink_to(target)
    places = theme / "48x48/places"
    places.rename(places.with_name("saved"))
    outside = base / "unrelated-directory"
    outside.mkdir()
    (outside / "keep").write_text("unchanged")
    places.symlink_to(outside, target_is_directory=True)
    run("remove", "violet", expected=1)
    assert (outside / "keep").read_text() == "unchanged"
    places.unlink()
    places.with_name("saved").rename(places)
    assert marker.is_file()

    # Root symlinks cannot redirect export, even to another directory owned by us.
    other = base / "redirected"
    other.mkdir()
    (base / "redirect").symlink_to(other, target_is_directory=True)
    assert run("status", override={"XDG_DATA_HOME": str(base / "redirect")})["violet"]["state"] == "unavailable"
    run("export", "grey", expected=1, override={"XDG_DATA_HOME": str(base / "redirect")})
    assert list(other.iterdir()) == []
    occupied = user_data / "icons/Valora-Papirus-Grey"
    occupied.mkdir()
    run("export", "grey", expected=1)
    assert occupied.is_dir()
    occupied.rmdir()
    occupied.symlink_to(outside, target_is_directory=True)
    run("export", "grey", expected=1)
    run("remove", "grey", expected=1)
    assert occupied.is_symlink()
    occupied.unlink()

    # Missing/untrusted source icon must not lead to an incomplete core set.
    source_link = papirus / "48x48/places/folder-grey.svg"
    source_link.unlink()
    svg(outside / "foreign.svg", "#000000")
    source_link.symlink_to(outside / "foreign.svg")
    assert not run("status")["grey"]["available"]
    run("export", "grey", expected=1)
    assert not occupied.exists()
    source_link.unlink()
    source_link.write_bytes(originals[source_link])
    assert all(path.read_bytes() == value for path, value in originals.items())
    shutil.rmtree(papirus)  # Only test fixture; simulate uninstall of package.
    assert not run("status")["violet"]["available"]
    assert run("remove", "violet")["violet"]["state"] == "absent"
    assert run("remove", "blue")["blue"]["state"] == "absent"
    assert sorted(path.name for path in (user_data / "icons").iterdir()) == []
print("PASS: user-only overlays, non-replacing concurrent export, Qt icon resolution/inheritance and non-following removal")
