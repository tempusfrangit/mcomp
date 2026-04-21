"""Unit tests for lib/mcomp.py. Stdlib only."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
MCOMP_PY = REPO / "lib" / "mcomp.py"


class McompCLI(unittest.TestCase):
    def setUp(self) -> None:
        self.root = Path(tempfile.mkdtemp())
        self.env = {**os.environ, "MCOMP_ROOT": str(self.root)}

    def run_cli(self, *args: str, check: bool = True) -> subprocess.CompletedProcess:
        return subprocess.run(
            [sys.executable, str(MCOMP_PY), *args],
            capture_output=True,
            text=True,
            env=self.env,
            check=check,
        )

    def test_reg_set_and_get(self) -> None:
        self.run_cli("reg-set", "kubectl", "native", "kubectl", "completion", "{shell}")
        r = self.run_cli("reg-get", "kubectl")
        self.assertEqual(r.stdout, "native\tkubectl completion {shell}\n")

    def test_reg_missing_returns_exit_1(self) -> None:
        r = self.run_cli("reg-get", "nope", check=False)
        self.assertEqual(r.returncode, 1)

    def test_reg_invalid_strategy(self) -> None:
        r = self.run_cli("reg-set", "x", "not-a-strategy", "gen", check=False)
        self.assertEqual(r.returncode, 2)

    def test_reg_list_sorted(self) -> None:
        self.run_cli("reg-set", "helm", "native", "helm", "completion", "{shell}")
        self.run_cli("reg-set", "kubectl", "static")
        r = self.run_cli("reg-list")
        cmds = [line.split("\t", 1)[0] for line in r.stdout.strip().splitlines()]
        self.assertEqual(cmds, sorted(cmds))

    def test_cfg_bool_coercion(self) -> None:
        self.run_cli("cfg-set", "sync.chezmoi", "true")
        data = json.loads((self.root / "config.json").read_text())
        self.assertIs(data["sync.chezmoi"], True)
        r = self.run_cli("cfg-get", "sync.chezmoi")
        self.assertEqual(r.stdout, "true\n")

    def test_cfg_unset_removes(self) -> None:
        self.run_cli("cfg-set", "k", "v")
        self.run_cli("cfg-unset", "k")
        r = self.run_cli("cfg-get", "k", check=False)
        self.assertEqual(r.returncode, 1)

    def test_atomic_write_survives_corrupt_tmp(self) -> None:
        """A stray .tmp file must not poison the final JSON."""
        self.run_cli("reg-set", "helm", "native", "helm", "completion", "{shell}")
        (self.root / "registry.json.tmp.99999").write_text("not json {")
        r = self.run_cli("reg-get", "helm")
        self.assertEqual(r.returncode, 0)

    def test_corrupt_registry_fails_loud_and_preserves_data(self) -> None:
        """A corrupt registry.json must NOT be silently overwritten."""
        corrupt = "{{{ not json"
        reg = self.root / "registry.json"
        reg.write_text(corrupt)

        # Read ops fail with CORRUPT_EXIT (3), not exit 0 with empty output.
        r = self.run_cli("reg-list", check=False)
        self.assertEqual(r.returncode, 3)
        self.assertIn("not valid JSON", r.stderr)

        # Write ops must NOT overwrite: file is unchanged after a failed reg-set.
        r = self.run_cli("reg-set", "kubectl", "native", "gen", check=False)
        self.assertEqual(r.returncode, 3)
        self.assertEqual(reg.read_text(), corrupt)

    def test_corrupt_config_fails_loud_and_preserves_data(self) -> None:
        corrupt = "not json at all"
        cfg = self.root / "config.json"
        cfg.write_text(corrupt)

        r = self.run_cli("cfg-set", "k", "v", check=False)
        self.assertEqual(r.returncode, 3)
        self.assertEqual(cfg.read_text(), corrupt)


if __name__ == "__main__":
    unittest.main()
