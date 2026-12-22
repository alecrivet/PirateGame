---
name: headless-testing
description: Run, write and debug tests and simulations without a window. Use when running tests, writing a test_*.gd file, checking work from the command line or CI, or when something passes headless but looks wrong in the game.
---

# Headless testing

**Headless** means Godot runs the real game code with no window or graphics card. That's how agents and GitHub check work. Nobody needs to open the editor.

| Want to check | Run | Window? |
|-|-|-|
| Rules, physics, networking | `python tools/test.py`, or `python tools/test.py deck boarding` for some | No |
| One test | `python tools/test.py deck --only=still` | No |
| The real game, played with keys and mouse | `python tools/test.py playthrough`. Add your feature to it | No |
| A full crew on a bad connection | `python tools/robots.py --players 4 --seconds 20` | No |
| Many seeded runs | `python tools/simulate.py SCENARIO` | No |
| How it looks | `python tools/shot.py out/x.png --at 10,5,10 --look 0,0,0` | Yes, but nobody sees it |
| Real frame rate | `python tools/robots.py --window` | Yes, but nobody sees it |

Headless draws nothing. A shader, color or light can be completely broken while every test passes, and frame rates mean nothing. **Anything visible needs a screenshot that you look at.**

## A script of your own

`tools/bin/godot/Godot_v4.8-stable_win64_console.exe --headless --path game -s FILE.gd`, where the script extends `SceneTree` and ends with `quit()`. Without `quit()` it runs forever. Use the `_console` program, or you'll see no output.

New classes aren't found until the project is imported: `--headless --path game --import`. `tools/test.py` does that for you.

**Working in an extra copy of the repo (`git worktree`)?** The tools run the main folder's Godot by themselves. Don't copy `tools/bin` or run `setup.ps1` there: Windows asks whoever is using the PC about the firewall for each new copy of the program.

**Need to draw?** Never start Godot with a window yourself, not even off-screen: on Windows it still flashes up and takes the keyboard from whoever is using the PC. Run `python tools/godot.py -s FILE.gd`, which hides it completely there. On a Mac it doesn't yet.

## Writing tests

- Extend `TestCase`, name methods `test_*`, and write the failing test first.
- Test the plain rules class if you can: no scene, no waiting.
- Time is simulated at 60 steps a second and runs faster than real time. Count steps; never wait on the PC's clock. Only networking and thread tests use `const REAL_TIME := true`.
- Chance comes from a fixed seed. Put the seed in the failure message.
- Slow file? `const SHARDS := 4` runs it as four processes. Each needs its own port, from `Options.number("shard")`. `tools/test_ports.py` checks that no two files share any.
- Break the code on purpose once, to see the test fail.

## When it goes wrong

| You see | Usually |
|-|-|
| `ran=0` | The filter matched nothing, or the script didn't load |
| Timed out after 60 s | Waiting for a signal that never came |
| `SCRIPT ERROR`, but the checks passed | It still counts as a failure. Fix it |
| Passes alone, fails with the rest | Shared port, static variable, or a `Tuning.override` never reset |
| Fails only sometimes | Real time or an unseeded random number. Fix it; don't rerun until green |
