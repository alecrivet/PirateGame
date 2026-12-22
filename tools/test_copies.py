"""The same code isn't written twice.

A copy is a run of RUN or more meaningful lines that shows up in two places, in two files or in one.
Blank lines, comments, imports, indentation, lines of pure data and what's inside strings don't count.
Changed names or numbers do, so a renamed copy gets through: ignoring those too would flag tables of
data. What to do instead of copying is in .claude/skills/code-structure/SKILL.md.
"""
import collections
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
PLACES = ["game/**/*.gd", "tools/*.py", "art/*.py"]
SKIP = "game/tests/"
# Shorter finds little more than lines that have to look alike. Longer misses real copies.
RUN = 6
# A run of one or two lines over and over, such as a model built box by box, is a list and no copy.
DIFFERENT = 4
ADVICE = ("Don't copy it: move these lines into one function or file that both places use, as "
          ".claude/skills/code-structure/SKILL.md explains.")

# Copies from before this check. This list only shrinks: never add to it.
# (what's copied, a line that's in the copy, the most lines it runs to, the files that have it)
KNOWN = [
    ("parsing a JSON catalog", "if json.parse(text) != OK:", 12, [
        "game/features.gd", "game/guns/gun_catalog.gd",
        "game/items/item_catalog.gd", "game/settings.gd", "game/things/condition_catalog.gd",
        "game/things/substance_catalog.gd", "game/things/thing_catalog.gd", "game/vfx/effect_catalog.gd",
        "game/world/sea_biome_catalog.gd"]),
    ("loading a JSON catalog and quitting if it's wrong", "var issue: String = check_text(text)", 10, [
        "game/guns/gun_catalog.gd", "game/items/item_catalog.gd",
        "game/things/condition_catalog.gd", "game/things/thing_catalog.gd"]),
    ("which cells to stream, nearest first", "_offsets.append(Vector2i(x, z))", 7, [
        "game/world/chunk_streamer.gd", "game/world/sea_prop_streamer.gd"]),
    ("adding a box collision shape", "shape.shape = box", 6, [
        "game/debug/debug_table.gd", "game/world/ground.gd"]),
]

# Comments are matched too, so that a quote inside one isn't read as the start of a string.
STRING_OR_COMMENT = re.compile(
    r'"""[\s\S]*?"""|\'\'\'[\s\S]*?\'\'\'|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|#[^\n]*')
IMPORT = re.compile(r"(import|from \S+ import)\b")

Copy = collections.namedtuple("Copy", "first first_at second second_at lines")


def meaningful(text):
    """The lines that count, as (line number, line with its strings blanked)."""
    def blank(found):
        return "" if found[0].startswith("#") else '""' + "\n" * found[0].count("\n")

    for number, line in enumerate(STRING_OR_COMMENT.sub(blank, text).split("\n"), 1):
        line = line.strip()
        # A line with no word in it is a bracket or a row of data.
        if re.search(r"[^\W\d]{2}|\b[^\W\d]\b", line) and not IMPORT.match(line):
            yield number, line


def copies(sources):
    """Every copy in {path: text}, each as long as it goes."""
    files = {path: list(meaningful(text)) for path, text in sorted(sources.items())}
    seen = collections.defaultdict(list)
    matches = collections.defaultdict(list)  # (first file, second file, how far apart) -> starts
    for path, lines in files.items():
        for start in range(len(lines) - RUN + 1):
            window = tuple(line for _, line in lines[start:start + RUN])
            if len(set(window)) < DIFFERENT:
                continue
            for other, at in seen[window]:
                if other != path or start - at >= RUN:
                    matches[other, path, start - at].append(at)
            seen[window].append((path, start))
    found = []
    for (first, second, apart), starts in matches.items():
        starts.sort()
        begin = 0
        for i, start in enumerate(starts):
            if i + 1 == len(starts) or starts[i + 1] != start + 1:
                lines = files[first][starts[begin]:start + RUN]
                found.append(Copy(first, lines[0][0], second, files[second][starts[begin] + apart][0],
                                  [line for _, line in lines]))
                begin = i + 1
    return sorted(found)


def judge(found, known):
    """The copies nobody has listed, and what's in the list but no longer copied."""
    new = []
    matched = set()
    for copy in found:
        entries = [(what, copy.first, copy.second) for what, line, most, files in known
                   if line in copy.lines and len(copy.lines) <= most and {copy.first, copy.second} <= set(files)]
        if not entries:
            new.append(copy)
        for what, first, second in entries:
            matched |= {(what, first), (what, second)}
    stale = [(what, path) for what, _, _, files in known for path in files if (what, path) not in matched]
    return new, stale


def describe(copy):
    return (f"{copy.first}:{copy.first_at} and {copy.second}:{copy.second_at} have the same {len(copy.lines)} lines:\n"
            + "".join(f"    {line}\n" for line in copy.lines))


def sources():
    paths = (path for pattern in PLACES for path in ROOT.glob(pattern))
    return {name: path.read_text("utf-8") for path in paths
            if not (name := path.relative_to(ROOT).as_posix()).startswith(SKIP)}


class Copies(unittest.TestCase):
    def test_nothing_is_copied(self):
        scripts = sources()
        self.assertTrue(scripts, "found no scripts to check")
        new, stale = judge(copies(scripts), KNOWN)
        if new:
            # One block of lines in ten files is 45 pairs, so show only the first few.
            more = [f"and {len(new) - 5} more"] if len(new) > 5 else []
            self.fail("\n".join(["copied code"] + [describe(copy) for copy in new[:5]] + more + [ADVICE]))
        self.assertEqual(stale, [], "no longer copied, so delete these files from KNOWN in tools/test_copies.py "
                                    "(and the whole entry if fewer than two are left)")


def made_up(name):
    return "\n".join([
        "static func _load() -> void:",
        f'\tvar text: String = read("{name}.json")',
        "\tvar json: JSON = JSON.new()",
        "\tif json.parse(text) != OK:",
        f'\t\tprinterr("{name}: ", json.get_error_message())',
        "\t\treturn",
        "\tkinds = json.data",
    ])


class TheCheck(unittest.TestCase):
    def test_it_finds_a_copy_despite_comments_spacing_and_strings(self):
        second = "extends Node\n\n" + made_up("hats").replace("\n", "\n\n    # Why.\n")
        found = copies({"a.gd": made_up("boots"), "b.gd": second})
        self.assertEqual([(c.first, c.first_at, c.second, c.second_at, len(c.lines)) for c in found],
                         [("a.gd", 1, "b.gd", 3, 7)])
        self.assertIn("a.gd:1 and b.gd:3", describe(found[0]))

    def test_it_finds_a_copy_within_one_file(self):
        found = copies({"a.gd": made_up("boots") + "\n\n" + made_up("boots")})
        self.assertEqual([(c.first_at, c.second_at) for c in found], [(1, 9)])

    def test_ordinary_code_passes(self):
        boxes, more_boxes = ("\n".join(f"box({x}, {n}, 0)" for n in range(20)) for x in (1, 2))
        same_box = "\n".join(["    box(0, 0, 0)"] * 20)
        table = "SIZES = {\n" + '    "a": [1, 2],\n' * 10 + "}"
        imports = "\n".join(f"import {name}" for name in ["json", "os", "re", "sys", "time", "math"])
        short = "\n".join(made_up("boots").split("\n")[:RUN - 1])
        self.assertEqual(copies({"a.py": boxes, "b.py": more_boxes}), [])
        for text in [same_box, table, imports]:
            self.assertEqual(copies({"a.py": text, "b.py": text}), [], text)
        self.assertEqual(copies({"a.gd": short, "b.gd": short}), [])

    def test_the_known_list_only_shrinks(self):
        line = "if json.parse(text) != OK:"
        found = copies({"a.gd": made_up("boots"), "b.gd": made_up("hats")})
        self.assertEqual(judge(found, [("json", line, 7, ["a.gd", "b.gd"])]), ([], []))
        self.assertEqual(judge(found, [("json", line, 7, ["a.gd", "b.gd", "c.gd"])]), ([], [("json", "c.gd")]))
        self.assertEqual(judge([], [("json", line, 7, ["a.gd"])]), ([], [("json", "a.gd")]))
        self.assertEqual(judge(found, []), (found, []))
        # A longer copy than the one that was listed is a new one.
        self.assertEqual(judge(found, [("json", line, 6, ["a.gd", "b.gd"])])[0], found)


if __name__ == "__main__":
    unittest.main()
