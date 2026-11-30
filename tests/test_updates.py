import importlib.machinery
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch


loader = importlib.machinery.SourceFileLoader("updates_backend", str(Path(__file__).resolve().parents[1] / "scripts/updates"))
spec = importlib.util.spec_from_loader(loader.name, loader)
updates = importlib.util.module_from_spec(spec)
loader.exec_module(updates)


class UpdateSettingsTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        config = patch.object(updates, "CONFIG", str(Path(directory.name) / "updates.json"))
        config.start()
        self.addCleanup(config.stop)

    def test_settings_preserve_existing_rules(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "updates.json"
            path.write_text(json.dumps({"ignore": ["held-*"], "important": ["kernel*"], "custom": 42}))
            with patch.object(updates, "CONFIG", str(path)):
                result = updates.configure({"manager": "pacman", "intervalMinutes": 0, "flatpak": False})
            self.assertEqual(result["custom"], 42)
            self.assertEqual(result["ignore"], ["held-*"])
            self.assertEqual(json.loads(path.read_text())["intervalMinutes"], 0)

    def test_invalid_existing_file_is_not_overwritten(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "updates.json"
            path.write_text("broken JSON")
            with patch.object(updates, "CONFIG", str(path)):
                with self.assertRaises(ValueError):
                    updates.configure({"manager": "auto"})
            self.assertEqual(path.read_text(), "broken JSON")

    def test_invalid_preferences_are_rejected(self):
        for changes in ({"intervalMinutes": -1}, {"flatpak": "false"}, {"manager": "unknown"}, {"manager": []}, {"dnfRepos": ["--disable-gpg"]}):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                updates.configure(changes)

    def test_manual_manager_and_flatpak_selection(self):
        self.assertEqual([s[0] for s in updates.selected_sources({"manager": "yay", "flatpak": False, "firmware": False})], ["pacman"])
        self.assertEqual([s[0] for s in updates.selected_sources({"manager": "dnf5"})], ["dnf", "flatpak", "firmware"])
        self.assertEqual(updates.selected_sources({"manager": "none", "flatpak": False, "firmware": False}), [])

    def test_firmware_check_and_toggle(self):
        fw_json = json.dumps({
            "Devices": [{
                "DeviceId": "dev-uefi-dbx",
                "Name": "UEFI dbx",
                "Version": "371",
                "Summary": "UEFI revocation database",
                "Releases": [{"Version": "466", "Summary": "Security update"}]
            }]
        })
        with patch.object(updates, "run", return_value=(0, fw_json, "")):
            found = updates.check_firmware()
        self.assertEqual(len(found), 1)
        self.assertEqual(found[0]["source"], "firmware")
        self.assertEqual(found[0]["pkgId"], "dev-uefi-dbx")
        self.assertEqual(found[0]["icon"], "shield")
        self.assertEqual(found[0]["old"], "371")
        self.assertEqual(found[0]["new"], "466")
        with patch.object(updates, "run", return_value=(2, "", "")):
            self.assertEqual(updates.check_firmware(), [])

    def test_icon_classification(self):
        self.assertEqual(updates.classify_icon("portage", "sys-kernel/gentoo-sources"), "cpu")
        self.assertEqual(updates.classify_icon("portage", "media-libs/mesa"), "gpu")
        self.assertEqual(updates.classify_icon("portage", "www-client/firefox-bin"), "globe")
        self.assertEqual(updates.classify_icon("portage", "app-editors/neovim"), "terminal")
        self.assertEqual(updates.classify_icon("firmware", "UEFI dbx"), "shield")
        self.assertEqual(updates.classify_icon("portage", "app-misc/jq"), "package")

    def test_ignore_and_view_mode_configuration(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "updates.json"
            with patch.object(updates, "CONFIG", str(path)):
                saved = updates.configure({"ignore": ["sys-kernel/*", "app-misc/foo"], "viewMode": "extended", "firmware": False})
            self.assertEqual(saved["ignore"], ["sys-kernel/*", "app-misc/foo"])
            self.assertEqual(saved["viewMode"], "extended")
            self.assertFalse(saved["firmware"])
        for bad in ({"ignore": ["--bad-flag"]}, {"ignore": ["bad space"]}, {"viewMode": "grid"}, {"firmware": "yes"}):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                updates.configure(bad)

    def test_single_package_upgrade_commands_and_validation(self):
        with patch.object(updates, "settings", return_value={"sudo": "sudo"}), \
                patch.object(updates, "sh", return_value=0) as terminal, \
                patch("builtins.input", return_value=""):
            updates.upgrade_pkg("portage", "app-editors/neovim", "gentoo")
            updates.upgrade_pkg("flatpak", "com.obsproject.Studio", "flathub")
            updates.upgrade_pkg("firmware", "dev-uefi-dbx", "fwupd")
            updates.upgrade_pkg("zypper", "mesa", "oss")
        self.assertEqual(terminal.call_args_list[0].args[0], ["sudo", "emerge", "-av", "--oneshot", "app-editors/neovim"])
        self.assertEqual(terminal.call_args_list[1].args[0], ["flatpak", "update", "com.obsproject.Studio"])
        self.assertEqual(terminal.call_args_list[2].args[0], ["sudo", "fwupdmgr", "update", "dev-uefi-dbx"])
        self.assertEqual(terminal.call_args_list[3].args[0], ["sudo", "zypper", "update", "mesa"])
        for bad_pkg in ("--evil", "foo;rm -rf /", ""):
            with self.subTest(bad_pkg=bad_pkg), self.assertRaises(ValueError):
                updates.upgrade_pkg("portage", bad_pkg)

    def test_portage_syncs_private_git_clone_even_when_local_md5_cache_exists(self):
        with tempfile.TemporaryDirectory() as directory:
            local_gentoo = Path(directory) / "var-gentoo"
            (local_gentoo / "metadata" / "md5-cache").mkdir(parents=True)
            cache_dir = Path(directory) / "cache"
            clone_git = cache_dir / "repos" / "gentoo" / ".git"
            clone_git.mkdir(parents=True)
            conf = f"[DEFAULT]\nmain-repo = gentoo\n[gentoo]\nlocation = {local_gentoo}\n[fiw]\nlocation = /var/db/repos/fiw\n"
            calls = []
            def fake_run(cmd, **kwargs):
                calls.append(cmd)
                if cmd[0] == "portageq":
                    return (0, conf, "")
                return (0, "", "")
            with patch.object(updates, "CACHE", str(cache_dir)), \
                    patch.object(updates, "have", return_value=False), \
                    patch.object(updates, "run", side_effect=fake_run):
                repos_txt, gentoo_loc = updates.portage_repos()
            self.assertEqual(gentoo_loc, str(cache_dir / "repos" / "gentoo"))
            self.assertIn(f"location = {cache_dir / 'repos' / 'gentoo'}", repos_txt)
            self.assertIn("location = /var/db/repos/fiw", repos_txt)
            self.assertTrue(any("fetch" in c for c in calls), "Must git-fetch private gentoo clone")

    def test_zypper_and_pikaur_support(self):
        zypper_out = (
            "S | Repository | Name | Current Version | Available Version | Arch\n"
            "--+------------+------+-----------------+-------------------+-----\n"
            "v | oss-update | mesa | 24.3.1          | 25.0.2            | x86_64\n"
        )
        with patch.object(updates, "run", return_value=(0, zypper_out, "")):
            found = updates.check_zypper()
        self.assertEqual(len(found), 1)
        self.assertEqual((found[0]["source"], found[0]["name"], found[0]["old"], found[0]["new"]),
                         ("zypper", "mesa", "24.3.1", "25.0.2"))
        with patch.object(updates, "have", side_effect=lambda name: name == "pikaur"):
            self.assertEqual(updates.aur_helper({"manager": "auto", "includeAur": True}), "pikaur")

    def test_missing_manual_manager_reports_error(self):
        with tempfile.TemporaryDirectory() as directory, patch.object(updates, "CACHE", directory), \
                patch.object(updates, "settings", return_value={"manager": "pacman", "flatpak": False}), \
                patch.object(updates, "have", return_value=False):
            result = updates.check(False)
        self.assertIn("not installed", result["sources"][0]["error"])

    def test_explicit_aur_helper_is_used(self):
        cfg = {"manager": "yay", "includeAur": True}
        def run(command, **kwargs):
            return (0, "linux 1 -> 2\n", "") if command[0] == "checkupdates" else (0, "aur-app 3 -> 4\n", "")
        with patch.object(updates, "settings", return_value=cfg), \
                patch.object(updates, "have", side_effect=lambda name: name in ("checkupdates", "paru", "yay")), \
                patch.object(updates, "run", side_effect=run) as runner:
            result = updates.check_pacman()
        self.assertEqual([i["repo"] for i in result], ["repo", "aur"])
        self.assertIn(unittest.mock.call(["yay", "-Qua"], timeout=600), runner.call_args_list)

    def test_aur_can_be_excluded(self):
        with patch.object(updates, "settings", return_value={"includeAur": False}), \
                patch.object(updates, "have", return_value=True), \
                patch.object(updates, "run", return_value=(0, "linux 1 -> 2\n", "")) as runner:
            result = updates.check_pacman()
        self.assertEqual(len(result), 1)
        self.assertEqual(runner.call_count, 1)

    def test_missing_selected_helper_does_not_fall_back(self):
        with patch.object(updates, "have", side_effect=lambda name: name == "paru"):
            with self.assertRaisesRegex(RuntimeError, "yay"):
                updates.aur_helper({"manager": "yay", "includeAur": True})

    def test_dnf_check_and_upgrade_use_the_same_selection(self):
        cfg = {"manager": "dnf5", "flatpak": False, "dnfRepoMode": "selected", "dnfRepos": ["fedora", "copr:example"], "sudo": "sudo"}
        def run(command, **kwargs):
            return (100, "hello.x86_64 2-1 copr:example\n", "") if command[0] == "dnf5" else (0, "hello 1-1\n", "")
        with patch.object(updates, "settings", return_value=cfg), \
                patch.object(updates, "have", side_effect=lambda name: name == "dnf5"), \
                patch.object(updates, "run", side_effect=run) as runner, \
                patch.object(updates, "sh", return_value=0) as terminal, patch("builtins.input", return_value=""):
            result = updates.check_dnf()
            updates.upgrade([])
        self.assertEqual(result[0]["repo"], "copr:example")
        self.assertIn("--repo=fedora,copr:example", runner.call_args_list[0].args[0])
        terminal.assert_called_once_with(["sudo", "dnf5", "upgrade", "--repo=fedora,copr:example"])

    def test_empty_explicit_repository_selection_is_an_error(self):
        with self.assertRaises(RuntimeError):
            updates.dnf_flags({"dnfRepoMode": "selected", "dnfRepos": []})


if __name__ == "__main__":
    unittest.main()
