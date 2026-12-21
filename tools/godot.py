"""Shared helpers for running Godot from the other tools."""
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
GODOT = ROOT / "tools" / "bin" / "godot" / "Godot_v4.8-stable_win64_console.exe"


def command(*engine_args, user_args=()):
    if not GODOT.exists():
        sys.exit("Godot is missing. Run: powershell -ExecutionPolicy Bypass -File tools/setup.ps1")
    args = [str(GODOT), "--path", str(GAME), *map(str, engine_args)]
    if user_args:
        args += ["--", *map(str, user_args)]
    return args


def run(*engine_args, user_args=(), timeout=60):
    """Run Godot to the end. Returns (exit code, combined output); code is None on timeout."""
    try:
        done = subprocess.run(command(*engine_args, user_args=user_args), stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, timeout=timeout)
        return done.returncode, done.stdout.decode("utf-8", "replace")
    except subprocess.TimeoutExpired as late:
        return None, (late.stdout or b"").decode("utf-8", "replace")


def import_project():
    """Refresh Godot's cache of scripts and assets. Stops everything if a script is broken."""
    code, output = run("--headless", "--import", timeout=300)
    problems = [line for line in output.splitlines() if "ERROR" in line or "Parse Error" in line]
    if code != 0 or problems:
        print(output)
        sys.exit(f"The project did not import cleanly (exit code {code}).")
