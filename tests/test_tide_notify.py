"""Notification source association without a live bus or compositor."""
import importlib.machinery
import importlib.util
import pathlib
import subprocess
import unittest
from unittest.mock import patch

loader = importlib.machinery.SourceFileLoader("tide_notify", str(pathlib.Path(__file__).parents[1] / "scripts/tide-notify"))
spec = importlib.util.spec_from_loader(loader.name, loader)
module = importlib.util.module_from_spec(spec)
loader.exec_module(module)


class NotificationTargetTests(unittest.TestCase):
    @patch.object(module.subprocess, "run")
    def test_exact_target_is_passed_as_data_without_shell_evaluation(self, run):
        run.side_effect = [subprocess.CompletedProcess([], 0, '{"ok":true,"data":{"window_id":42}}'), subprocess.CompletedProcess([], 0)]
        self.assertEqual(module.main(["--window-id", "42", "Claude", "$(anything)"]), 0)
        self.assertEqual(run.call_args_list[0].args[0], ["tidectl", "--json", "resolve-window", "--window-id", "42"])
        self.assertEqual(run.call_args_list[1].args[0][-3:], ["--", "Claude", "$(anything)"])
        self.assertIn("string:x-tidewm-window-id:42", run.call_args_list[1].args[0])

    @patch.object(module.subprocess, "run")
    def test_ambiguous_source_does_not_send_a_misleading_notification(self, run):
        run.return_value = subprocess.CompletedProcess([], 1, '{"ok":false,"error":"ambiguous source"}')
        self.assertEqual(module.main(["--pid", "123", "Done"]), 1)
        self.assertEqual(run.call_count, 1)

    @patch.object(module.subprocess, "run")
    def test_default_resolves_the_producers_parent_process(self, run):
        run.side_effect = [subprocess.CompletedProcess([], 0, '{"ok":true,"data":{"window_id":9}}'), subprocess.CompletedProcess([], 0)]
        with patch.object(module.os, "getppid", return_value=4321):
            self.assertEqual(module.main(["Done"]), 0)
        self.assertEqual(run.call_args_list[0].args[0][-2:], ["--pid", "4321"])


if __name__ == "__main__":
    unittest.main()
