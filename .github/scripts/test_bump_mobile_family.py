#!/usr/bin/env python3
"""Focused tests for the family version bump and debug APK gate."""

from __future__ import annotations

import importlib.util
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("bump-mobile-family.py")
SPEC = importlib.util.spec_from_file_location("bump_mobile_family", SCRIPT)
assert SPEC and SPEC.loader
bump = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(bump)


def write_pubspec(path: Path, version: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(f"name: immich_mobile\nversion: {version}\n")


class ParseAndBumpTests(unittest.TestCase):
    def test_parse_family_version(self) -> None:
        prefix, family, build = bump.parse_family_version("version: 3.4.3-pu4-f6+6\n")
        self.assertEqual(prefix, "3.4.3-pu4-f")
        self.assertEqual(family, 6)
        self.assertEqual(build, 6)

    def test_bump_raises_family_and_version_code(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            pubspec = Path(tmp) / "pubspec.yaml"
            write_pubspec(pubspec, "3.4.3-pu4-f6+6")
            outputs = bump.bump_pubspec(pubspec)
            self.assertEqual(outputs["version"], "3.4.3-pu4-f7+7")
            self.assertIn("version: 3.4.3-pu4-f7+7", pubspec.read_text())


class GateTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.repo = Path(self.tmp.name)
        subprocess.run(["git", "init"], cwd=self.repo, check=True, capture_output=True)
        subprocess.run(
            ["git", "config", "user.email", "test@example.com"],
            cwd=self.repo,
            check=True,
            capture_output=True,
        )
        subprocess.run(
            ["git", "config", "user.name", "Test"],
            cwd=self.repo,
            check=True,
            capture_output=True,
        )
        write_pubspec(self.repo / "mobile" / "pubspec.yaml", "3.4.3-pu4-f6+6")
        (self.repo / "README.md").write_text("one\n")
        subprocess.run(["git", "add", "."], cwd=self.repo, check=True, capture_output=True)
        subprocess.run(
            ["git", "commit", "-m", "initial"],
            cwd=self.repo,
            check=True,
            capture_output=True,
        )
        self.initial = subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=self.repo, text=True
        ).strip()

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def commit(self, message: str) -> str:
        subprocess.run(["git", "add", "."], cwd=self.repo, check=True, capture_output=True)
        subprocess.run(
            ["git", "commit", "-m", message],
            cwd=self.repo,
            check=True,
            capture_output=True,
        )
        return subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=self.repo, text=True
        ).strip()

    def decide(self, **kwargs: str) -> dict[str, str]:
        defaults = {
            "event_name": "push",
            "ref": "refs/heads/feature",
            "before": self.initial,
            "message": "feat: ordinary change",
            "repo": self.repo,
        }
        defaults.update(kwargs)
        return bump.decide(**defaults)

    def test_ordinary_commit_without_version_code_change_skips_build(self) -> None:
        (self.repo / "README.md").write_text("two\n")
        self.commit("feat: ordinary change")
        result = self.decide()
        self.assertEqual(result["version_code_changed"], "false")
        self.assertEqual(result["should_build"], "false")
        self.assertEqual(result["should_bump"], "false")

    def test_version_code_change_builds_without_bumping(self) -> None:
        write_pubspec(self.repo / "mobile" / "pubspec.yaml", "3.4.3-pu4-f7+7")
        self.commit("chore: bump mobile version to 3.4.3-pu4-f7+7")
        result = self.decide()
        self.assertEqual(result["version_code_changed"], "true")
        self.assertEqual(result["should_build"], "true")
        self.assertEqual(result["should_bump"], "false")

    def test_push_to_main_without_version_code_change_bumps_only(self) -> None:
        (self.repo / "README.md").write_text("landed\n")
        self.commit("feat: finished work")
        result = self.decide(ref="refs/heads/main")
        self.assertEqual(result["should_build"], "false")
        self.assertEqual(result["should_bump"], "true")

    def test_main_bump_commit_builds_and_does_not_bump_again(self) -> None:
        write_pubspec(self.repo / "mobile" / "pubspec.yaml", "3.4.3-pu4-f7+7")
        self.commit("chore: bump mobile version to 3.4.3-pu4-f7+7")
        result = self.decide(ref="refs/heads/main")
        self.assertEqual(result["should_build"], "true")
        self.assertEqual(result["should_bump"], "false")

    def test_skip_ci_commit_does_not_build_or_bump(self) -> None:
        write_pubspec(self.repo / "mobile" / "pubspec.yaml", "3.4.3-pu4-f7+7")
        self.commit("chore: bump mobile version to 3.4.3-pu4-f7+7 [skip ci]")
        result = self.decide(ref="refs/heads/main", message="chore: bump [skip ci]")
        self.assertEqual(result["should_build"], "false")
        self.assertEqual(result["should_bump"], "false")

    def test_workflow_dispatch_builds_without_bumping(self) -> None:
        result = self.decide(event_name="workflow_dispatch", ref="refs/heads/feature")
        self.assertEqual(result["should_build"], "true")
        self.assertEqual(result["should_bump"], "false")


if __name__ == "__main__":
    unittest.main()
