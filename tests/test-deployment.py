import importlib.util
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("deployment", Path(__file__).resolve().parents[1] / "scripts/deployment.py")
d = importlib.util.module_from_spec(spec)
spec.loader.exec_module(d)


class DeploymentTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.addCleanup(patch.stopall)
        patch.object(d, "STATE", self.root / "state").start()

    def test_shell_files_are_managed_on_bare_metal_only(self):
        bare = {str(p) for p in d.paths("bare-metal")}
        vm = {str(p) for p in d.paths("vm")}
        qml = sorted((d.REPO / "config/quickshell/aether").iterdir())
        self.assertTrue(qml)
        for f in qml:
            self.assertIn(str(d.CONFIG / "quickshell/aether" / f.name), bare)
        self.assertIn(str(d.HOME / ".local/bin/aether-shell"), bare)
        self.assertFalse([p for p in vm if "quickshell" in p or p.endswith("aether-shell")])
        # Waybar remains installed as the alternative shell.
        self.assertIn(str(d.CONFIG / "waybar/config.jsonc"), bare)

    def test_existing_missing_symlink(self):
        a, b, c = [self.root / name for name in ("a", "b", "c")]
        a.write_text("before")
        a.chmod(0o600)
        c.symlink_to(a)
        backup = self.root / "backup"
        records = d.capture(backup, [a, b, c])
        a.write_text("after")
        a.chmod(0o644)
        b.write_text("new")
        c.unlink()
        c.write_text("replacement")
        d.restore(backup, records)
        self.assertEqual(a.read_text(), "before")
        self.assertEqual(a.stat().st_mode & 0o777, 0o600)
        self.assertFalse(b.exists())
        self.assertTrue(c.is_symlink())
        self.assertEqual(os.readlink(c), str(a))

    def test_drift(self):
        a = self.root / "managed"
        a.write_text("before")
        d.atomic_json(d.STATE / "deployed.json", {"checksums": {str(a): d.digest(a)}})
        self.assertEqual(d.drift(), [])
        a.write_text("after")
        self.assertEqual(d.drift(), [str(a)])

    def test_failed_install_restores(self):
        a = self.root / "managed"
        a.write_text("before")
        def install(*args):
            a.write_text("failed")
            return 7
        with patch.object(d, "paths", return_value=[a]), patch.object(d, "validate"), \
             patch.object(d, "git_revision", return_value="abc"), patch.object(d, "root_backup", return_value=[]), \
             patch.object(d, "root_restore") as restore, patch.object(d.subprocess, "call", side_effect=install):
            self.assertEqual(d.run("vm", "en_US.UTF-8", "us"), 7)
            self.assertEqual(a.read_text(), "before")
            restore.assert_called_once()
            self.assertIsNone(d.current())
            journal = next(d.STATE.glob("deployments/*/journal.json"))
            self.assertEqual(d.read_json(journal)["result"], "failed-config-restored")

    def test_nix_config_is_managed_for_every_profile(self):
        for profile in ("bare-metal", "vm"):
            self.assertIn(d.CONFIG / "nix/nix.conf", d.paths(profile))
        self.assertEqual((d.REPO / "config/nix/nix.conf").read_text(),
                         "experimental-features = nix-command flakes\n")
        shared = (d.REPO / "packages/shared.txt").read_text().split()
        self.assertIn("nix", shared)


if __name__ == "__main__":
    unittest.main()
