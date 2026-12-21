"""Code never names a substance, condition or kind of thing, and no data for them is left unused.

The rules of this are in .claude/skills/game-systems/SKILL.md. That every condition is given by some
substance is checked in game/tests/test_conditions.gd.
"""
import json
import pathlib
import re
import unittest

GAME = pathlib.Path(__file__).resolve().parent.parent / "game"
SKILL = "Rules read numbers and never name a thing: see .claude/skills/game-systems/SKILL.md."

# Comments are matched too, so that a quote inside one isn't read as the start of a string.
STRING_OR_COMMENT = re.compile(r'"""[\s\S]*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|#[^\n]*')

# Where a name is fair, told by what comes before it on the line. Keep this short, and say why.
FAIR_FOR_ANY_NAME = [
    r'features\.on\(&$',  # a feature flag that happens to share the name
    r'VoxelModels\.create\(&$',  # a model that happens to share the name, such as the pirate's
]
# Whoever adds a thing has to say what kind it is, as in conditions.add(id, &"pirate", where).
FAIR_FOR_KINDS_OF_THINGS = FAIR_FOR_ANY_NAME + [r'\badd\(.*,\s*&$']

# A substance that is meant to do nothing anywhere goes here, with the reason.
GIVES_NOTHING = {}


def data(name):
    return json.loads((GAME / "data" / name).read_text("utf-8"))


def code():
    """The text of every script in the game that isn't a test."""
    return {path.relative_to(GAME).as_posix(): path.read_text("utf-8")
            for path in GAME.rglob("*.gd") if "tests" not in path.relative_to(GAME).parts}


def strings(text):
    """Every string in a script, as (line number, what's before it on the line, what it says)."""
    for found in STRING_OR_COMMENT.finditer(text):
        if not found[0].startswith("#"):
            start = text.rfind("\n", 0, found.start()) + 1
            quotes = 3 if found[0].startswith('"""') else 1
            yield text.count("\n", 0, start) + 1, text[start:found.start()], found[0][quotes:-quotes]


def named(text, names, fair):
    """The lines that name one of these, as (line number, name)."""
    return [(line, said) for line, before, said in strings(text)
            if said in names and not any(re.search(pattern, before) for pattern in fair)]


class OneSystem(unittest.TestCase):
    def test_code_names_no_particular_one(self):
        kinds = [
            ("substance", set(data("substances.json")), FAIR_FOR_ANY_NAME),
            ("condition", set(data("conditions.json")), FAIR_FOR_ANY_NAME),
            ("kind of thing", set(data("things.json")), FAIR_FOR_KINDS_OF_THINGS),
        ]
        scripts = code()
        self.assertTrue(scripts, "found no scripts to check")
        wrong = [f'game/{path}:{line} names the {what} "{name}"'
                 for path, text in sorted(scripts.items())
                 for what, names, fair in kinds
                 for line, name in named(text, names, fair)]
        if wrong:
            self.fail("\n".join(wrong + [SKILL, "Put what makes it special in its data entry and read that. If this is "
                                         "only the same word for something else, add an exception in "
                                         "tools/test_one_system.py"]))

    def test_every_substance_does_something(self):
        useless = [name for name, places in data("substances.json").items()
                   if not any(places[place]["gives"] for place in places if place != "from")]
        self.assertEqual(sorted(set(useless) - set(GIVES_NOTHING)), [],
                         f"gives no condition anywhere. Give it one, or add the reason to GIVES_NOTHING. {SKILL}")
        self.assertEqual(sorted(set(GIVES_NOTHING) - set(useless)), [], "take it out of GIVES_NOTHING")

    def test_every_effect_is_used(self):
        effects = set(data("effects.json"))
        used = {said for text in code().values() for _, _, said in strings(text)}
        for path in (GAME / "data").glob("*.json"):
            if path.name != "effects.json":
                used |= set(re.findall(r'"(\w+)"', path.read_text("utf-8")))
        self.assertEqual(sorted(effects - used), [],
                         f"in effects.json, but no condition looks like it and no code plays it. {SKILL}")

    def test_it_tells_a_name_from_a_fair_word(self):
        script = "\n".join([
            '## A comment may say "rum".',
            'if id == &"rum":  # and "rum"',
            "\tpour({'rum': 1.0})",
            'features.on(&"rum")',
            'add(player(id), &"pirate", place)',
            'if kind == &"pirate":',
            'print("rum and water # not a comment", "rum")',
        ])
        self.assertEqual(named(script, {"rum"}, FAIR_FOR_ANY_NAME), [(2, "rum"), (3, "rum"), (7, "rum")])
        self.assertEqual(named(script, {"pirate"}, FAIR_FOR_KINDS_OF_THINGS), [(6, "pirate")])


if __name__ == "__main__":
    unittest.main()
