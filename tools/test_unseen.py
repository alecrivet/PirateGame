"""Checks that the tools never put a window on anyone's screen.

    python -m unittest tools/test_unseen.py
"""
import pathlib
import subprocess
import sys
import tempfile
import time
import unittest

TOOLS = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))

import unseen  # noqa: E402

WHERE = """
import ctypes
user, kernel = ctypes.WinDLL('user32'), ctypes.WinDLL('kernel32')
user.GetThreadDesktop.restype = ctypes.c_void_p
name = ctypes.create_unicode_buffer(256)
user.GetUserObjectInformationW(ctypes.c_void_p(user.GetThreadDesktop(kernel.GetCurrentThreadId())), 2, name, 512, None)
print(name.value)
"""


class UnseenTests(unittest.TestCase):
    def run_python(self, code, timeout=20):
        with tempfile.TemporaryFile() as log:
            process = unseen.start([sys.executable, "-c", code], log)
            result = process.wait(timeout)
            log.seek(0)
            return result, log.read().decode().strip()

    def test_output_and_exit_code_come_back(self):
        self.assertEqual(self.run_python("import sys; print('a \"b\" & c'); sys.exit(3)"), (3, 'a "b" & c'))

    @unittest.skipUnless(sys.platform == "win32", "only Windows has desktops")
    def test_runs_on_a_desktop_nobody_sees(self):
        self.assertEqual(self.run_python(WHERE), (0, unseen.DESKTOP))

    def test_can_be_stopped(self):
        with tempfile.TemporaryFile() as log:
            process = unseen.start([sys.executable, "-c", "import time; time.sleep(60)"], log)
            self.assertIsNone(process.poll())
            began = time.time()
            with self.assertRaises(subprocess.TimeoutExpired):
                process.wait(0.2)
            process.kill()
            process.wait(10)
            self.assertLess(time.time() - began, 10)

    def test_no_tool_opens_a_window_by_itself(self):
        for path in TOOLS.glob("*.py"):
            words = path.read_text("utf-8")
            if path.name not in ("godot.py", "test_unseen.py"):
                self.assertFalse("Popen(godot.command" in words, f"{path.name}: use godot.start")
                self.assertFalse("-4000,-4000" in words, f"{path.name}: off-screen windows still flash up")


if __name__ == "__main__":
    unittest.main()
