"""Build the Windows Boost archive and separate local launchers. Python 3.11+."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import struct
import zipfile


REPO = Path(__file__).absolute().parents[2]
FOLDER = "ZeroDepth-090-Boost"
PLAYER = ("ZeroDepth.exe", "ZeroDepth.pck", "zd_native.windows.template_release.x86_64.dll")
LICENSES = (
    "AccessKit-AUTHORS.txt",
    "AccessKit-LICENSE-APACHE.txt",
    "AccessKit-LICENSE-MIT.txt",
    "AccessKit-LICENSE.chromium.txt",
    "Godot-AUTHORS.md",
    "Godot-COPYRIGHT.txt",
    "Godot-LICENSE.txt",
    "godot-cpp-LICENSE.md",
)
PUBLIC = (*PLAYER, "Play Safe.cmd", "Read Me.txt", "Changes.en.md", "Changes.es.md",
          *("Licenses/" + name for name in LICENSES))
MANIFEST = "Checksums.sha256"
PROFILE = "Zero Depth 090 Boost"
NOTES = """ZERO DEPTH   /   VERSION {version}
Windows x64     Godot 4.8 stable     Windows Boost

Extract the entire folder before launching ZeroDepth.exe. Play Safe.cmd
runs the same game with safe rendering. Both use the same Windows account
and keep your current Boost progress. A new run can replace Continue.

The first visit may take longer while the renderer prepares. Keep the
matching executable, game pack and native DLL together. Close the game
before installing an update. Back up your progress before downgrading.

Read Changes.en.md or Changes.es.md for the release notes. The Licenses
folder contains the engine and library notices. Checksums.sha256 lists
the files supplied with this build.
"""


def require(value, message):
    if not value:
        raise ValueError(message)


def direct(path: Path) -> Path:
    """Reject Windows junctions as well as symlinks, including parent directories."""
    path = Path(os.path.abspath(path))
    for part in (*reversed(path.parents), path):
        try:
            attributes = part.lstat()
        except FileNotFoundError:
            break
        require(not stat.S_ISLNK(attributes.st_mode)
                and not (getattr(attributes, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT),
                f"Refusing a linked path at {part}")
    return path


def digest(path):
    with direct(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def put(path, text):
    path = direct(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="ascii", newline="\r\n") as f:
        f.write(text.replace("\r\n", "\n"))


def copy(source, dest):
    source, dest = direct(source), direct(dest)
    require(source.is_file(), f"Missing input {source}")
    dest.parent.mkdir(parents=True, exist_ok=True)
    with source.open("rb") as src, dest.open("xb") as dst:
        shutil.copyfileobj(src, dst, 1024 * 1024)
    require(digest(source) == digest(dest), f"Copy differs for {dest.name}")


def check_name(name):
    parts = PurePosixPath(name.lower()).parts
    require(parts and not name.startswith("/") and not any(c in name for c in ("\\", ":", "\0")),
            f"Bad pack path {name}")
    forbidden = {"..", "playerdata", "saves", "profiles", "backups", "preview data", "qa",
                 "profile.json", "boot_warm.cfg", "override.cfg", "editor_data"}
    require(not forbidden.intersection(parts) and parts[0] not in {"tests", "docs", "scripts", "encounters"}
            and not parts[-1].endswith((".save", ".save.remap", ".log", ".bak", ".tmp", ".dmp"))
            and not parts[-1].startswith("profile.bad."), f"Private or test file in game pack: {name}")


def check_pack(pack, version):
    """Read the actual unencrypted Godot 4.8 PCK index, including remapped names."""
    with direct(pack).open("rb") as stream:
        header = struct.unpack("<4sIIIIIQQ", stream.read(40))
        require(header[:6] == (b"GDPC", 4, 4, 8, 0, 2), "Expected a Godot 4.8 release pack")
        base, directory = header[-2:]
        stream.seek(directory)
        count, = struct.unpack("<I", stream.read(4))
        names = set()
        project = None
        for _ in range(count):
            length, = struct.unpack("<I", stream.read(4))
            require(0 < length < 65536, "Invalid pack filename length")
            name = stream.read(length).rstrip(b"\0").decode()
            check_name(name)
            offset, size, flags = struct.unpack("<QQ16xI", stream.read(36))
            require(not flags and name not in names and base + offset + size <= directory,
                    f"Unexpected pack entry {name}")
            names.add(name)
            if name == "project.binary":
                project = (base + offset, size)
        require(not stream.read(1) and project is not None, "Missing project or unexpected trailer")
        stream.seek(project[0])
        data = stream.read(project[1])
        require(PROFILE.encode() in data and version.encode() in data, "Wrong profile or version in export")
        require(("data/patch_notes/v" + version + ".tres.remap") in names
                or ("data/patch_notes/v" + version + ".tres") in names, "Release notes missing")
        return count


def reject_local_text(name, data):
    text = data.decode("utf-8-sig").replace("\\", "/").lower()
    require(not re.search(r"\b[a-z]:/(?:users|zerodepth)/", text)
            and not any(p in text for p in ("playerdata/zerodepth", "preview data/campaign",
                                              "encounters/saves", "set \"appdata=")),
            f"Local-only data in {name}")


def list_public(folder):
    """Compare the two known directories only. Never walk neighboring profiles or kits."""
    expected = {n for n in PUBLIC if "/" not in n} | {MANIFEST, "Licenses"}
    require({p.name for p in direct(folder).iterdir()} == expected, "Unexpected release contents")
    require({p.name for p in direct(folder / "Licenses").iterdir()} == set(LICENSES),
            "Unexpected license contents")
    for name in PUBLIC:
        if name not in PLAYER:
            reject_local_text(name, direct(folder / name).read_bytes())
    return {name: digest(folder / name) for name in (*PUBLIC, MANIFEST)}


def verify_zip(folder, archive):
    approved = list_public(folder)
    require((folder / MANIFEST).read_text(encoding="ascii").splitlines()
            == [f"{approved[name]}  {name}" for name in PUBLIC], "Unexpected checksum list")
    with zipfile.ZipFile(direct(archive)) as z:
        require(z.namelist() == [FOLDER + "/" + name for name in approved], "Unexpected archive entries")
        for name, value in approved.items():
            with z.open(FOLDER + "/" + name) as f:
                require(hashlib.file_digest(f, "sha256").hexdigest() == value, f"Bad ZIP entry {name}")
    return approved


def archive_player(folder, version):
    approved = list_public(folder)
    archive = direct(folder.parent / f"ZeroDepth-{version}-Windows-Boost.zip")
    with zipfile.ZipFile(archive, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=2) as z:
        for name in approved:
            z.write(direct(folder / name), FOLDER + "/" + name,
                    compress_type=zipfile.ZIP_STORED if name.endswith(".pck") else zipfile.ZIP_DEFLATED)
    verify_zip(folder, archive)
    put(archive.with_suffix(".zip.sha256"), f"{digest(archive)}  {archive.name}\n")
    return archive


def local_commands(workspace, folder, kit, label):
    """Only private, interactive commands redirect the Windows player profile."""
    workspace, folder, kit = map(direct, (workspace, folder, kit))
    require(re.fullmatch(r"[a-zA-Z0-9._-]+", label) and label not in {".", ".."}, "Invalid build label")
    require(workspace.drive.lower() == "d:" and kit == workspace / "Playtests" / label
            and folder.is_relative_to(workspace) and not folder.is_relative_to(workspace / "PlayerData"),
            "Local launchers need a separate D: playtest directory")
    for value in (str(workspace), str(folder)):
        require(value.isascii() and all(c not in value for c in '%"!\r\n'), "Unsupported batch path")
    template = (REPO / "scripts/delivery/play_local.cmd.in").read_text(encoding="ascii")
    key = label + "-" + digest(folder / "ZeroDepth.pck")[:16]
    for name, option in [("Play Preview.cmd", ""), ("Play Safe.cmd", " --render-thread safe")]:
        cmd = (template.replace("@WORKSPACE@", str(workspace)).replace("@GAME@", str(folder))
               .replace("@KEY@", key).replace("@OPTIONS@", option))
        put(kit / name, cmd)
        if not option:
            put(workspace / f"Play Zero Depth {label}.cmd", cmd)


def build(workspace, player, licenses, preview=None, evidence=None):
    workspace, player = map(direct, (workspace, player))
    require(workspace.drive.lower() == "d:" and workspace.parent != workspace, "Use a D: workspace")
    require(not player.is_relative_to(workspace / "PlayerData"), "Use a release export")
    require(not any(direct(player / p).exists() for p in ("override.cfg", "project.godot", "_sc_", "_sc_.txt")),
            "Use the unmodified export")
    project = (REPO / "project.godot").read_text(encoding="utf-8")
    version = re.search(r'^config/version="(\d+\.\d+\.\d+)"$', project, flags=re.MULTILINE).group(1)
    label = version if not preview else version + "-" + preview
    require(re.fullmatch(r"[A-Za-z0-9._-]+", label), "Invalid release label")
    kit = direct(workspace / "Playtests" / label)
    folder = direct(kit / "Game" if preview else workspace / "Builds" / version / FOLDER)
    require(not any(p.exists() for p in (folder, kit, direct(workspace / f"Play Zero Depth {label}.cmd"))),
            "Use a fresh build label and preserve earlier builds")
    template = json.loads((REPO / "docs/boost/engine/godot-template.json").read_text())
    require(digest(player / PLAYER[0]) == template["exported_exe_sha256"].lower(), "Unexpected Boost executable")
    require(digest(player / PLAYER[2]) == digest(REPO / "native/bin" / PLAYER[2]), "Native release DLL differs")
    if evidence is not None:
        require(evidence == {p: digest(player / p) for p in PLAYER}, "The tested build has changed")
    if not preview:
        require(licenses is not None and not direct(licenses).is_relative_to(workspace / "PlayerData"),
                "Provide the release notices")
        for name in LICENSES:
            require(direct(licenses / name).is_file(), f"Missing license {name}")
    count = check_pack(player / PLAYER[1], version)
    for name in PLAYER:
        copy(player / name, folder / name)
    archive = None
    if not preview:
        for name in LICENSES:
            copy(licenses / name, folder / "Licenses" / name)
        copy(REPO / "scripts/Play Safe.cmd", folder / "Play Safe.cmd")
        for lang, suffix in (("en", ""), ("es", ".es")):
            copy(REPO / f"docs/patch-notes/v{version}{suffix}.md", folder / f"Changes.{lang}.md")
        put(folder / "Read Me.txt", NOTES.format(version=version))
        put(folder / MANIFEST, "".join(f"{digest(folder / n)}  {n}\n" for n in PUBLIC))
        archive = archive_player(folder, version)
    local_commands(workspace, folder, kit, label)
    print("Validated", count, "game pack entries")
    if archive:
        print("Public ZIP", archive)
    print("Private local launchers", kit)
    return folder, kit, archive


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--workspace", type=Path, required=True)
    cli.add_argument("--player", type=Path, default=REPO / "build/parallel")
    cli.add_argument("--licenses", type=Path, help="Directory containing the eight release notices")
    cli.add_argument("--preview", help="Unique private build suffix, skips the public archive")
    args = cli.parse_args()
    if not args.preview and not args.licenses:
        cli.error("Pass --licenses for a release or --preview NAME for a local playtest")
    build(args.workspace, args.player, args.licenses, args.preview)
