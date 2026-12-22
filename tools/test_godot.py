"""Checks that every working copy runs the same Godot.

    python -m unittest tools/test_godot.py
"""
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

import godot  # noqa: E402


class MainFolderTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = pathlib.Path(folder.name).resolve()
        self.main = self.root / "main"
        self.copy = self.root / "copy"
        (self.main / ".git" / "worktrees" / "copy").mkdir(parents=True)
        self.copy.mkdir()

    def test_an_extra_working_copy_uses_the_main_folder(self):
        (self.copy / ".git").write_text(f"gitdir: {self.main.as_posix()}/.git/worktrees/copy\n", "utf-8")
        self.assertEqual(godot.main_folder(self.copy), self.main)

    def test_the_main_folder_uses_itself(self):
        self.assertEqual(godot.main_folder(self.main), self.main)

    def test_so_does_a_folder_without_git(self):
        self.assertEqual(godot.main_folder(self.copy), self.copy)

    def test_a_submodule_is_not_a_working_copy(self):
        (self.copy / ".git").write_text(f"gitdir: {self.main.as_posix()}/.git/modules/copy\n", "utf-8")
        self.assertEqual(godot.main_folder(self.copy), self.copy)


if __name__ == "__main__":
    unittest.main()
