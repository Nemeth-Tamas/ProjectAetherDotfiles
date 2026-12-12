#!/usr/bin/env python3
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("shortcuts", Path(__file__).resolve().parents[1] / "scripts/apply-kde-shortcuts.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

class MappingTests(unittest.TestCase):
    def test_unique_keys_and_actions(self):
        bindings = m.mappings() + [([slug, "_launch"], key) for slug, _, _, _, key in m.LAUNCHERS]
        self.assertEqual(len(bindings), len({key for _, key in bindings}))
        self.assertEqual(len(bindings), len({tuple(a[:2]) for a, _ in bindings}))
    def test_desktop_and_direction_coverage(self):
        keys = {key for _, key in m.mappings()}
        for n in range(1, 10):
            for mods in (m.META, m.META | m.SHIFT):
                self.assertIn(mods | ord(str(n)), keys)
        for key in m.ARROWS.values():
            for mods in (m.META, m.META | m.SHIFT, m.META | m.CTRL, m.META | m.ALT):
                self.assertIn(mods | key, keys)

if __name__ == "__main__":
    unittest.main()
