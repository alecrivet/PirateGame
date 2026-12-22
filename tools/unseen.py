"""Starts programs whose windows nobody sees.

A window placed off-screen still flashes up on Windows and takes the keyboard from whoever is typing. So there,
programs get a desktop of their own that is never shown. Elsewhere this is an ordinary start.
"""
import ctypes
import subprocess
import sys

DESKTOP = "pirate-pictures"
ALL_ACCESS = 0x10000000
USE_HANDLES = 0x100
NO_CONSOLE = 0x08000000
STILL_RUNNING = 0x102
FOREVER = 0xFFFFFFFF


def start(args, log):
    """Like subprocess.Popen with its output going to an open file. Never falls back to a visible window."""
    if sys.platform != "win32":
        return subprocess.Popen(args, stdout=log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL)
    return _Hidden(args, log)


class _Hidden:
    """The part of subprocess.Popen the tools need."""

    def __init__(self, args, log):
        import msvcrt
        import os
        from ctypes import wintypes

        class Startup(ctypes.Structure):
            _fields_ = [("size", wintypes.DWORD), ("_1", wintypes.LPWSTR), ("desktop", wintypes.LPWSTR),
                        ("title", wintypes.LPWSTR), ("_2", wintypes.DWORD * 7), ("flags", wintypes.DWORD),
                        ("_3", wintypes.WORD * 2), ("_4", ctypes.c_void_p), ("stdin", wintypes.HANDLE),
                        ("stdout", wintypes.HANDLE), ("stderr", wintypes.HANDLE)]

        class Started(ctypes.Structure):
            _fields_ = [("process", wintypes.HANDLE), ("thread", wintypes.HANDLE),
                        ("pid", wintypes.DWORD), ("thread_id", wintypes.DWORD)]

        user = ctypes.WinDLL("user32", use_last_error=True)
        self._kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        user.CreateDesktopW.restype = wintypes.HANDLE
        user.CreateDesktopW.argtypes = [wintypes.LPCWSTR, ctypes.c_void_p, ctypes.c_void_p, wintypes.DWORD,
                                        wintypes.DWORD, ctypes.c_void_p]
        self._kernel.WaitForSingleObject.argtypes = [wintypes.HANDLE, wintypes.DWORD]
        self._kernel.GetExitCodeProcess.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
        self._kernel.CloseHandle.argtypes = [wintypes.HANDLE]
        # Opens it if another program made it first. It disappears with the last program that uses it.
        if not user.CreateDesktopW(DESKTOP, None, None, 0, ALL_ACCESS, None):
            raise ctypes.WinError(ctypes.get_last_error())
        self.returncode = None
        with open(os.devnull, "rb") as nothing:
            startup, started = Startup(), Started()
            startup.size = ctypes.sizeof(Startup)
            startup.desktop = DESKTOP
            startup.flags = USE_HANDLES
            startup.stdin = msvcrt.get_osfhandle(nothing.fileno())
            startup.stdout = startup.stderr = msvcrt.get_osfhandle(log.fileno())
            for handle in (startup.stdin, startup.stdout):
                os.set_handle_inheritable(handle, True)
            line = ctypes.create_unicode_buffer(subprocess.list2cmdline(map(str, args)))
            made = self._kernel.CreateProcessW(None, line, None, None, True, NO_CONSOLE, None, None,
                                               ctypes.byref(startup), ctypes.byref(started))
            problem = ctypes.get_last_error()
            os.set_handle_inheritable(startup.stdout, False)
        if not made:
            raise ctypes.WinError(problem)
        self._kernel.CloseHandle(started.thread)
        self._process, self.pid = started.process, started.pid

    def poll(self):
        return self._look(0)

    def wait(self, timeout=None):
        if self._look(FOREVER if timeout is None else int(timeout * 1000)) is None:
            raise subprocess.TimeoutExpired("a hidden program", timeout)
        return self.returncode

    def kill(self):
        # Godot's console program starts the real one, so end both.
        if self.poll() is None:
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(self.pid)], capture_output=True)

    def _look(self, milliseconds):
        if self.returncode is None and self._kernel.WaitForSingleObject(self._process, milliseconds) != STILL_RUNNING:
            code = ctypes.c_ulong()
            self._kernel.GetExitCodeProcess(self._process, ctypes.byref(code))
            self.returncode = code.value
            self._kernel.CloseHandle(self._process)
        return self.returncode
