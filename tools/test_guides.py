"""Keeps the guides for people and agents working: one entry point, valid skills, no dead links."""
import pathlib
import re
import subprocess
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SKILLS = sorted((ROOT / ".claude" / "skills").glob("*/SKILL.md"))
PAGES = [ROOT / "AGENTS.md", ROOT / "README.md", ROOT / "CONTRIBUTING.md",
         *sorted((ROOT / "docs" / "design").glob("*.md")), *SKILLS]


class Guides(unittest.TestCase):
    def test_agents_md_is_the_only_entry_point(self):
        tracked = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
        extra = [path for path in tracked.splitlines() if path.lower().endswith("claude.md")]
        self.assertEqual(extra, [], "Put this in AGENTS.md. Claude Code ignores AGENTS.md when a CLAUDE.md exists.")
        self.assertTrue((ROOT / "AGENTS.md").exists())

    def test_links_lead_somewhere(self):
        for page in PAGES:
            text = page.read_text(encoding="utf-8")
            links = [page.parent / link.split("#")[0] for link in re.findall(r"\]\(([^)#][^)]*)\)", text)
                     if not link.startswith("http")]
            links += [ROOT / path for path in re.findall(r"`(\.claude/skills/[^`*]+|docs/[^`*]+\.md)`", text)]
            for link in links:
                self.assertTrue(link.exists(), f"{page.relative_to(ROOT)} points to {link}")

    def test_skills_can_be_loaded(self):
        for skill in SKILLS:
            found = re.match(r"---\r?\nname: (\S+)\r?\ndescription: (.+?)\r?\n---\r?\n", skill.read_text(encoding="utf-8"))
            self.assertIsNotNone(found, f"{skill} needs a name and a description")
            self.assertEqual(found[1], skill.parent.name)
            self.assertLessEqual(len(found[2]), 1024)
            self.assertNotIn(": ", found[2], f"{skill}: a colon in the description breaks it")


if __name__ == "__main__":
    unittest.main()
