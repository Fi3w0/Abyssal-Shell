"""Exercise the real panel layout service without a desktop or user files."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest


@unittest.skipUnless(shutil.which("qs"), "Quickshell is required")
class PanelLayoutTests(unittest.TestCase):
    def test_external_atomic_saves_reload_repeatedly(self):
        with tempfile.TemporaryDirectory(prefix="abyssal-layout-test-") as directory:
            root = Path(directory)
            services = root / "services"
            services.mkdir()
            shutil.copy2(Path(__file__).resolve().parents[1] / "services/PanelLayout.qml",
                         services / "PanelLayout.qml")
            runtime = root / "runtime"
            runtime.mkdir(mode=0o700)
            layout = root / "config/abyssal/layout.json"
            layout.parent.mkdir(parents=True)

            def save(size, look):
                draft = layout.with_suffix(".new")
                draft.write_text(json.dumps({"version": 2, "monitors": {
                    "Test": {"panels": [{"edge": "top", "size": size,
                                         "look": look, "items": ["clock"]}]}}}))
                os.replace(draft, layout)

            save(32, "glass")
            harness = root / "shell.qml"
            harness.write_text('''import Quickshell
import Quickshell.Io
import "services"
ShellRoot {
    IpcHandler {
        target: "test"
        function state(): string {
            return JSON.stringify(PanelLayout.panelsFor("Test"));
        }
    }
}
''')
            env = dict(os.environ, XDG_CONFIG_HOME=str(root / "config"),
                       XDG_CACHE_HOME=str(root / "cache"),
                       XDG_RUNTIME_DIR=str(runtime), QT_QPA_PLATFORM="offscreen",
                       QT_QUICK_BACKEND="software",
                       DBUS_SESSION_BUS_ADDRESS="unix:path=" + str(root / "no-bus"))
            # A desktop platform theme (gtk3) needs a display and aborts headless.
            for key in ("WAYLAND_DISPLAY", "WAYLAND_SOCKET", "DISPLAY", "TIDEWM_SOCKET", "QT_QPA_PLATFORMTHEME"):
                env.pop(key, None)
            command = ["qs", "-p", str(harness)]
            with (root / "shell.log").open("w+") as log:
                shell = subprocess.Popen(command, env=env, stdout=log, stderr=log)
                try:
                    for size, look in ((32, "glass"), (33, "solid"), (48, "glass")):
                        save(size, look)
                        deadline = time.monotonic() + 5
                        while time.monotonic() < deadline:
                            response = subprocess.run(command + ["ipc", "call", "test", "state"],
                                                      env=env, capture_output=True, text=True,
                                                      timeout=2)
                            try:
                                panel = json.loads(response.stdout)[0]
                            except (ValueError, IndexError):
                                panel = {}
                            if panel.get("size") == size and panel.get("look") == look:
                                break
                            time.sleep(.05)
                        else:
                            log.seek(0)
                            self.fail(f"Panel did not reload {size}px {look}: {log.read()}")
                finally:
                    shell.terminate()
                    try:
                        shell.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        shell.kill()
                        shell.wait()


if __name__ == "__main__":
    unittest.main()
