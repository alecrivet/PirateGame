"""Tests for simulate.py, using the made-up scenario in game/sim/toy_scenario.gd.

tools/test.py runs this file along with the Godot tests, and has already imported the project by then.
"""
import contextlib
import io
import json
import pathlib
import tempfile
import unittest
from unittest import mock

import godot
import simulate

# Both match toy_scenario.gd.
BROKEN_SEED = 999999
MISUSED_SEED = 888888


class Command(unittest.TestCase):
    def setUp(self):
        # Importing while other tests run could change files under them.
        self.enter(mock.patch.object(godot, "import_project"))
        self.folder = pathlib.Path(self.enter(tempfile.TemporaryDirectory()))

    def enter(self, manager):
        """Like TestCase.enterContext, which only exists from Python 3.11."""
        value = manager.__enter__()
        self.addCleanup(manager.__exit__, None, None, None)
        return value

    def simulate(self, *args):
        """Returns (exit code, everything printed)."""
        printed = io.StringIO()
        with contextlib.redirect_stdout(printed):
            try:
                simulate.main([str(arg) for arg in args])
                code = 0
            except SystemExit as stop:
                code = stop.code
        if isinstance(code, str):  # sys.exit("message") prints the message and exits 1.
            return 1, printed.getvalue() + code
        return code or 0, printed.getvalue()

    def report(self, name, *args):
        path = self.folder / "new folder" / name
        code, printed = self.simulate(*args, "--out", path)
        self.assertTrue(path.exists(), printed)
        return json.loads(path.read_text(encoding="utf-8")), code

    def test_report_has_every_run_and_a_summary(self):
        report, code = self.report("a.json", "toy", "--runs", 5, "--first-seed", 3, "--processes", 2)
        self.assertEqual(code, 0)
        self.assertEqual([run["seed"] for run in report["runs"]], [3, 4, 5, 6, 7])
        seconds = sorted(run["seconds"] for run in report["runs"])
        numbers = report["summary"]["numbers"]["seconds"]
        self.assertEqual(set(numbers), {"mean", "median", "p5", "p95"})
        self.assertAlmostEqual(numbers["mean"], sum(seconds) / 5)
        self.assertEqual(numbers["median"], seconds[2])
        self.assertEqual(report["summary"]["failing_seeds"], [])

    def test_splitting_does_not_change_the_report(self):
        one, _ = self.report("one.json", "toy", "--runs", 7, "--processes", 1)
        three, _ = self.report("three.json", "toy", "--runs", 7, "--processes", 3)
        self.assertEqual(one, three)

    def test_failed_limit_exits_1_and_names_the_seeds(self):
        code, printed = self.simulate("toy", "--runs", 2, "--first-seed", 8, "--set", "ship.max_speed=0")
        self.assertEqual(code, 1)
        self.assertIn("FAIL  arrived.mean is 0, allowed 0.99 to 1", printed)
        self.assertIn("Failing seeds: 8, 9", printed)

    def test_compare_shows_both_side_by_side(self):
        before, _ = self.report("before.json", "toy", "--runs", 3)
        code, printed = self.simulate("toy", "--runs", 3, "--set", "ship.max_speed=5",
                                      "--compare", self.folder / "new folder" / "before.json")
        self.assertEqual(code, 0)
        line = next(line for line in printed.splitlines() if line.startswith("seconds.median"))
        _, old, new, change, share = line.split()
        self.assertEqual(float(old), float(simulate.show(before["summary"]["numbers"]["seconds"]["median"])))
        self.assertAlmostEqual(float(new), 2 * float(old), delta=1)
        self.assertTrue(change.startswith("+"), line)
        self.assertTrue(share.startswith("(+"), line)

    def test_script_error_in_one_run_fails_everything(self):
        out = self.folder / "broken.json"
        code, printed = self.simulate("toy", "--runs", 3, "--first-seed", BROKEN_SEED - 1,
                                      "--processes", 1, "--out", out)
        self.assertEqual(code, 1)
        self.assertIn(f"Script error in seed {BROKEN_SEED}", printed)
        self.assertIn("toy_scenario.gd:", printed)
        self.assertFalse(out.exists())

    def test_stuck_or_crashed_process_fails_everything(self):
        with mock.patch.object(godot, "run", return_value=(None, "SEED 4\n")):
            code, printed = self.simulate("toy", "--runs", 1)
            self.assertEqual(code, 1)
            self.assertIn("Seed 4 was still running after", printed)
        with mock.patch.object(godot, "run", return_value=(-1073741819, "SEED 4\nCrash!")):
            code, printed = self.simulate("toy", "--runs", 1)
            self.assertEqual(code, 1)
            self.assertIn("Godot stopped early in seed 4 (exit code -1073741819)", printed)
            self.assertIn("Crash!", printed)

    def test_misspelled_number_in_a_scenario_fails_everything(self):
        code, printed = self.simulate("toy", "--runs", 1, "--first-seed", MISUSED_SEED)
        self.assertEqual(code, 1)
        self.assertIn(f"Seed {MISUSED_SEED}: Tuning: ship.json has no number called \"wings\"", printed)

    def test_unknown_scenario_lists_the_known_ones(self):
        code, printed = self.simulate("dragon", "--runs", 1)
        self.assertEqual(code, 1)
        self.assertRegex(printed, r'^There is no scenario called "dragon"\. Known scenarios: .*toy')

    def test_bad_set_is_explained(self):
        for setting, message in (("ship.wings=2", 'ship.json has no number called "wings"'),
                                 ("ship.max_speed", "--set needs data.key=number")):
            code, printed = self.simulate("toy", "--runs", 1, "--set", setting)
            self.assertEqual(code, 1)
            self.assertTrue(printed.startswith(message), printed)

    def test_unusable_compare_file_is_explained_before_running(self):
        bad = self.folder / "bad.json"
        with mock.patch.object(godot, "run", side_effect=AssertionError("ran anyway")):
            code, printed = self.simulate("toy", "--compare", bad)
            self.assertEqual((code, printed), (1, f"There is no report at {bad}"))
            for text in ("", "[]", "{}", '{"scenario": "toy", "first_seed": 1, "set": [], "runs": [], "summary": {}}'):
                bad.write_text(text, encoding="utf-8")
                code, printed = self.simulate("toy", "--compare", bad)
                self.assertEqual((code, printed), (1, f"{bad} is not a report made with --out"))
            summary = {"runs": 0, "numbers": {}, "failing_seeds": []}
            bad.write_text(json.dumps({"scenario": "fight", "first_seed": 1, "set": [], "runs": [],
                                       "summary": summary}), encoding="utf-8")
            code, printed = self.simulate("toy", "--compare", bad)
            self.assertEqual((code, printed), (1, f"{bad} is about fight, not toy"))


class Numbers(unittest.TestCase):
    def test_percentiles(self):
        numbers = simulate.summarize([{"seed": n, "arrived": True, "x": n} for n in range(101)])["numbers"]
        self.assertEqual(numbers["x"], {"mean": 50, "median": 50, "p5": 5, "p95": 95})

    def test_percentiles_fall_between_runs(self):
        numbers = simulate.summarize([{"seed": n, "arrived": True, "x": n} for n in (0, 1)])["numbers"]
        self.assertEqual(numbers["x"], {"mean": 0.5, "median": 0.5, "p5": 0.05, "p95": 0.95})

    def test_text_is_left_out_and_missing_values_are_skipped(self):
        summary = simulate.summarize([{"seed": 1, "arrived": True, "end": "dock", "x": 4},
                                      {"seed": 2, "arrived": False}])
        self.assertEqual(set(summary["numbers"]), {"arrived", "x"})
        self.assertEqual(summary["numbers"]["arrived"]["mean"], 0.5)
        self.assertEqual(summary["numbers"]["x"]["mean"], 4)
        self.assertEqual(summary["failing_seeds"], [2])

    def test_limits(self):
        numbers = {"arrived": {"mean": 0.99}, "x": {"median": 5}}
        # A Vector2 holds 0.99 as slightly more than that. 990 of 1,000 must still pass.
        self.assertTrue(simulate.judge(numbers, {"arrived.mean": [0.9900000095367432, 1]})[0]["ok"])
        self.assertTrue(simulate.judge(numbers, {"x.median": [None, 5]})[0]["ok"])
        self.assertTrue(simulate.judge(numbers, {"x.median": [5, None]})[0]["ok"])
        self.assertFalse(simulate.judge(numbers, {"x.median": [5.1, None]})[0]["ok"])
        self.assertFalse(simulate.judge(numbers, {"x.median": [0, 4.9]})[0]["ok"])

    def test_limit_on_an_unknown_number_is_a_mistake(self):
        with self.assertRaisesRegex(SystemExit, 'limit on "x.middle"'):
            simulate.judge({"x": {"median": 5}}, {"x.middle": [0, 1]})


if __name__ == "__main__":
    unittest.main()
