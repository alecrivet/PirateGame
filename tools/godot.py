"""Shared helpers for running Godot from the other tools. Also runs it for your own scripts, with no window in sight:

    python tools/godot.py -s out/my_pictures.gd -- --my-option=1
"""
import pathlib
import subprocess
import sys
import tempfile

import unseen

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME = ROOT / "game"


def main_folder(root):
    """The folder an extra working copy (git worktree) was made from, or the folder itself."""
    link = root / ".git"
    if link.is_file():
        inside = pathlib.Path(link.read_text("utf-8").removeprefix("gitdir:").strip())
        if inside.parent.name == "worktrees":
            return (root / inside).resolve().parents[2]
    return root


# One Godot for all working copies: Windows asks about the firewall for each new copy of the program.
GODOT = main_folder(ROOT) / "tools" / "bin" / "godot" / "Godot_v4.8-stable_win64_console.exe"


def command(*engine_args, user_args=()):
    if not GODOT.exists():
        setup = GODOT.parents[2] / "setup.ps1"
        sys.exit(f"Godot is missing. Run: powershell -ExecutionPolicy Bypass -File {setup}")
    args = [str(GODOT), "--path", str(GAME), *map(str, engine_args)]
    if user_args:
        args += ["--", *map(str, user_args)]
    return args


def run(*engine_args, user_args=(), timeout=60):
    """Run Godot to the end. Returns (exit code, combined output); code is None on timeout."""
    with tempfile.TemporaryFile() as log:
        process = start(*engine_args, user_args=user_args, log=log)
        try:
            code = process.wait(timeout)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(10)
            code = None
        log.seek(0)
        return code, log.read().decode("utf-8", "replace")


def start(*engine_args, user_args=(), log):
    """Start Godot without waiting. Its window, if it has one, never shows up on anybody's screen."""
    args = command(*engine_args, user_args=user_args)
    if "--headless" in args:
        return subprocess.Popen(args, stdout=log, stderr=subprocess.STDOUT)
    if sys.platform != "win32":
        args[1:1] = ["--position", "-4000,-4000"]  # The best there is without a hidden desktop.
    return unseen.start(args, log)


def import_project():
    """Refresh Godot's cache of scripts and assets. Stops everything if a script is broken."""
    code, output = run("--headless", "--import", timeout=300)
    problems = [line for line in output.splitlines() if "ERROR" in line or "Parse Error" in line]
    if code != 0 or problems:
        print(output)
        sys.exit(f"The project did not import cleanly (exit code {code}).")


if __name__ == "__main__":
    mine = sys.argv[1:]
    split = mine.index("--") if "--" in mine else len(mine)
    # Godot looks for scripts inside the game folder, so spell out where yours is.
    engine = [str(pathlib.Path(arg).resolve()) if arg.endswith(".gd") and pathlib.Path(arg).exists() else arg
              for arg in mine[:split]]
    result, words = run(*engine, user_args=mine[split + 1:], timeout=300)
    print(words)
    sys.exit(1 if result is None else result)
