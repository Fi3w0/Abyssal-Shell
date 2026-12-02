"""Small gSlapper video backend for Abyssal's wallpaper worker.

The shell already knows how to run one video player per output. This module
wraps gSlapper behind the same start/pause/stop surface the worker uses, so
the wallpaper picker and monitor hotplug keep working without teaching the
QML side about a second daemon.
"""
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path


class GslapperVideo:
    def __init__(self, output, source, socket_path, config):
        self.output = output
        self.source = source
        self.socket = Path(socket_path)
        self.fit = "fit" if config.get("fit") == "fit" else "crop"
        self.process = None
        self.requested_pause = False

    @staticmethod
    def available():
        return shutil.which("gslapper") is not None

    def _options(self):
        # gSlapper splits spaces into pipeline options. `loop` and `no-audio`
        # are its own flags; panscan 1.0 crops, 0.0 fits.
        panscan = "0.0" if self.fit == "fit" else "1.0"
        return "loop no-audio panscan=" + panscan

    def _command(self, line, timeout=1.0):
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
            client.settimeout(timeout)
            client.connect(str(self.socket))
            client.sendall((line + "\n").encode())
            data = b""
            while True:
                chunk = client.recv(4096)
                if not chunk:
                    break
                data += chunk
                if data.endswith(b"\n"):
                    break
        reply = data.decode(errors="replace").strip()
        if reply.startswith("ERROR"):
            raise OSError(reply)
        return reply

    def start(self, timeout=5.0):
        self.socket.unlink(missing_ok=True)
        # Abyssal already pauses videos when the output is covered. Do not add
        # gSlapper's -p: its auto-pause can stay latched after a layer surface
        # stops receiving frame callbacks, leaving the wallpaper frozen.
        args = [
            "gslapper", "-l", "bottom", "-I", str(self.socket),
            "-o", self._options(), self.output, self.source,
        ]
        self.process = subprocess.Popen(
            args, stdout=subprocess.DEVNULL, stderr=sys.stderr,
        )
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if self.process.poll() is not None:
                return False
            try:
                if self._command("query").startswith("STATUS:"):
                    return True
            except OSError:
                pass
            time.sleep(0.05)
        self.stop()
        return False

    def set_paused(self, paused):
        paused = paused is True
        if self.process is None or paused == self.requested_pause:
            return
        try:
            self._command("pause" if paused else "resume")
        except OSError:
            return
        self.requested_pause = paused

    def alive(self):
        return self.process is not None and self.process.poll() is None

    def stop(self):
        if self.process is None:
            return
        self.process.terminate()
        try:
            self.process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()
        self.process = None
        self.requested_pause = False
        self.socket.unlink(missing_ok=True)
