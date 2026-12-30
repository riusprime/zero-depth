"""Run with Python 3.11+ in an empty private D: staging area, outside the game."""
import os
from pathlib import Path
import stat
import subprocess as sp
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import package_boost as pkg


class PublicArchive(unittest.TestCase):
    def test_bad_paths(self):
        for name in (
            "profile.json", "profiles/test.json", "encounters/saves/test.save",
            "Encounters/01.cmd", "old.save.remap", "profile.bad.5.json",
            "scripts/tools.gd", "Backups/run.bak", "../data", "D:/root",
            "PlayerData/ZeroDepth/anything", "QA/trace.json", "override.cfg",
        ):
            with self.subTest(name=name), self.assertRaises(ValueError):
                pkg.check_name(name)
        pkg.check_name("data/encounters/combat_lab.tres.remap")

    def test_reparse_parent_stops_before_child(self):
        parent = Path.cwd() / "Stub Link"
        original = Path.lstat
        calls = []

        def attributes(path):
            calls.append(path)
            if path == parent:
                return type("Link", (), {"st_mode": stat.S_IFDIR,
                                         "st_file_attributes": stat.FILE_ATTRIBUTE_REPARSE_POINT})
            return original(path)

        with patch.object(Path, "lstat", attributes), self.assertRaises(ValueError):
            pkg.direct(parent / "Never Read")
        self.assertEqual(calls[-1], parent)

    def test_archive_members(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / pkg.FOLDER
            for name in pkg.PUBLIC:
                pkg.put(folder / name, "synthetic release file")
            pkg.put(folder / pkg.MANIFEST,
                    "".join(f"{pkg.digest(folder / n)}  {n}\n" for n in pkg.PUBLIC))
            pkg.put(root / "Preview Data/Encounters/Saves/test.save", "not for distribution")
            pkg.put(root / "PlayerData/fixture.json", "not for distribution")
            z = pkg.archive_player(folder, "1.2.3")
            with zipfile.ZipFile(z) as archive:
                self.assertEqual(len(archive.infolist()), 16)
                self.assertFalse(any("Preview" in p or "PlayerData" in p or "Encounter" in p
                                     for p in archive.namelist()))
            with zipfile.ZipFile(z, "a") as archive:
                archive.writestr("profile.json", "bad output")
            with self.assertRaises(ValueError):
                pkg.verify_zip(folder, z)
            pkg.put(folder / "rogue.save", "bad input")
            with self.assertRaises(ValueError):
                pkg.list_public(folder)

    def test_local_paths_in_public_text(self):
        for text in (b"Local files in D:/zerodepth/Builds", b"PlayerData/ZeroDepth/Backups",
                     b"c:\\Users\\Test\\AppData", b"Encounters/Saves/01.save"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                pkg.reject_local_text("Read Me.txt", text)


@unittest.skipUnless(os.name == "nt", "Windows launcher test")
class PrivateProfiles(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="Boost profile test ")
        self.addCleanup(self.temp.cleanup)
        self.workspace = Path(self.temp.name)
        self.assertEqual(self.workspace.drive.lower(), "d:")
        self.game = self.workspace / "Builds/0.0.1" / pkg.FOLDER
        self.session = self.workspace / "PlayerData/ZeroDepth"
        self.profile = self.session / "Roaming" / pkg.PROFILE
        self.first = self.profile / "profile.json"
        self.slot = self.profile / "saves/run.save"
        for name in pkg.PLAYER:
            pkg.put(self.game / name, "inert test file")

    def make(self, label):
        kit = self.workspace / "Playtests" / label
        pkg.local_commands(self.workspace, self.game, kit, label)
        return kit

    def run_stub(self, cmd, expected=0, verify=False):
        data = cmd.read_text(encoding="ascii")
        self.assertEqual(data.count("\nstart "), 1)
        # Exercise only the preparation prefix. The test script cannot launch a player.
        stub = data.split("\nstart ")[0] + "\necho Target=%APPDATA%\nexit /b 0\n:incomplete\n" \
            + data.split("\n:incomplete\n")[1]
        self.assertNotIn("start ", stub.lower())
        probe = cmd.with_name("Test " + cmd.name)
        if not probe.exists():
            pkg.put(probe, stub)
        result = sp.run([os.environ["COMSPEC"], "/d", "/c", probe.name] + (["--verify"] if verify else []),
                        cwd=probe.parent, timeout=30, stdin=sp.DEVNULL, stdout=sp.PIPE,
                        stderr=sp.STDOUT, creationflags=sp.CREATE_NO_WINDOW)
        self.assertEqual(result.returncode, expected, result.stdout)
        if expected == 0 and not verify:
            self.assertIn(b"Target=" + str(self.session / "Roaming").encode("ascii"), result.stdout)

    def test_absence_does_not_create_new_profile(self):
        cmd = self.make("0.0.1") / "Play Preview.cmd"
        self.run_stub(cmd, verify=True)
        self.run_stub(cmd, expected=3)
        self.assertFalse(self.session.exists())

    def test_both_modes_and_new_build(self):
        pkg.put(self.first, '{"progress":{"fragments":17}}')
        pkg.put(self.slot, "synthetic run")
        pkg.put(self.profile / "shader_cache/gpu", "ignore")
        before = pkg.digest(self.first)
        first = self.make("0.0.1")
        self.assertIn("--render-thread safe", (first / "Play Safe.cmd").read_text())
        self.run_stub(first / "Play Preview.cmd")
        backups = self.session / "Backups"
        d1, = [d for d in backups.iterdir() if d.is_dir()]
        self.assertEqual(pkg.digest(d1 / "profile.json"), before)
        self.assertEqual(pkg.digest(d1 / "saves/run.save"), pkg.digest(self.slot))
        self.assertFalse((d1 / "shader_cache").exists())
        self.first.write_text('{"progress":{"fragments":24}}', encoding="ascii")
        current = pkg.digest(self.first)
        self.run_stub(first / "Play Safe.cmd")
        self.run_stub(self.make("0.0.2") / "Play Preview.cmd")
        d2, = [d for d in backups.iterdir() if d.is_dir() and d != d1]
        self.assertEqual(pkg.digest(d1 / "profile.json"), before)
        self.assertEqual(pkg.digest(d2 / "profile.json"), current)
        self.assertEqual(pkg.digest(self.first), current)

    def test_incomplete_backup_blocks_run(self):
        pkg.put(self.first, '{"progress":{"fragments":17}}')
        cmd = self.make("0.0.1") / "Play Preview.cmd"
        key = "0.0.1-" + pkg.digest(self.game / pkg.PLAYER[1])[:16]
        pkg.put(self.session / "Backups" / ("Before-" + key) / "pending", "incomplete")
        before = pkg.digest(self.first)
        self.run_stub(cmd, expected=4)
        self.assertEqual(pkg.digest(self.first), before)


if __name__ == "__main__":
    unittest.main()
