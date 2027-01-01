#!/usr/bin/env python3
"""Family version helpers for the debug APK workflow.

Version names look like 3.4.3-pu4-f1:
  3.4.3  PixelUnion / Immich base
  pu4    PixelUnion tag
  f1     family build on that base

The PixelUnion prefix is left unchanged. Only fN and the build number rise.

Default invocation bumps mobile/pubspec.yaml. Other commands support the
workflow gate:

  read                 print version_name, version_code, and version
  changed --before SHA print whether versionCode changed vs that commit
  decide               print should_build / should_bump for a workflow event
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
PUBSPEC = REPO_ROOT / "mobile" / "pubspec.yaml"
PUBSPEC_GIT_PATH = "mobile/pubspec.yaml"
VERSION_RE = re.compile(
    r"^version:\s*(\d+\.\d+\.\d+-pu\d+-f)(\d+)\+(\d+)[ \t]*$",
    re.M,
)
ZERO_SHA_RE = re.compile(r"^0+$")
SKIP_CI = "[skip ci]"


class VersionParseError(ValueError):
    """Raised when a pubspec does not contain a family version line."""


def parse_family_version(text: str, source: str = "pubspec") -> tuple[str, int, int]:
    match = VERSION_RE.search(text)
    if not match:
        raise VersionParseError(
            f"Could not parse family version in {source}. "
            "Expected version: <base>-pu<n>-f<n>+<versionCode>"
        )
    return match.group(1), int(match.group(2)), int(match.group(3))


def format_outputs(prefix: str, family: int, build: int) -> dict[str, str]:
    version_name = f"{prefix}{family}"
    return {
        "version_name": version_name,
        "version_code": str(build),
        "version": f"{version_name}+{build}",
    }


def print_outputs(values: dict[str, str]) -> None:
    for key, value in values.items():
        print(f"{key}={value}")


def read_pubspec_text(path: Path = PUBSPEC) -> str:
    return path.read_text()


def git_show_pubspec(rev: str, repo: Path = REPO_ROOT) -> str:
    result = subprocess.run(
        ["git", "show", f"{rev}:{PUBSPEC_GIT_PATH}"],
        cwd=repo,
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        raise FileNotFoundError(
            f"Could not read {PUBSPEC_GIT_PATH} at {rev}: {result.stderr.strip()}"
        )
    return result.stdout


def version_code_from_text(text: str, source: str = "pubspec") -> int:
    return parse_family_version(text, source)[2]


def is_missing_before(before: str | None) -> bool:
    return not before or bool(ZERO_SHA_RE.fullmatch(before))


def resolve_before_rev(before: str | None, repo: Path = REPO_ROOT) -> str | None:
    if not is_missing_before(before):
        return before
    # New branch: compare with the merge-base on main when that commit exists.
    for candidate in ("origin/main", "main"):
        result = subprocess.run(
            ["git", "merge-base", "HEAD", candidate],
            cwd=repo,
            check=False,
            capture_output=True,
            text=True,
        )
        if result.returncode == 0 and result.stdout.strip():
            return result.stdout.strip()
    return None


def version_code_changed(before: str | None, repo: Path = REPO_ROOT) -> tuple[bool, int, int | None]:
    current = version_code_from_text(read_pubspec_text(repo / PUBSPEC_GIT_PATH), str(repo / PUBSPEC_GIT_PATH))
    before_rev = resolve_before_rev(before, repo)
    if before_rev is None:
        return True, current, None
    previous = version_code_from_text(
        git_show_pubspec(before_rev, repo),
        f"{before_rev}:{PUBSPEC_GIT_PATH}",
    )
    return current != previous, current, previous


def decide(
    *,
    event_name: str,
    ref: str,
    before: str | None,
    message: str,
    repo: Path = REPO_ROOT,
) -> dict[str, str]:
    current_text = read_pubspec_text(repo / PUBSPEC_GIT_PATH)
    prefix, family, build = parse_family_version(current_text, str(repo / PUBSPEC_GIT_PATH))
    outputs = format_outputs(prefix, family, build)
    outputs["version_code_changed"] = "false"
    outputs["should_build"] = "false"
    outputs["should_bump"] = "false"
    outputs["skip_reason"] = ""

    if event_name == "workflow_dispatch":
        outputs["should_build"] = "true"
        outputs["skip_reason"] = "workflow_dispatch builds the current versionCode"
        return outputs

    if SKIP_CI in (message or ""):
        outputs["skip_reason"] = "commit message contains [skip ci]"
        return outputs

    changed, current, previous = version_code_changed(before, repo)
    outputs["version_code"] = str(current)
    outputs["previous_version_code"] = "" if previous is None else str(previous)
    outputs["version_code_changed"] = "true" if changed else "false"

    if changed:
        outputs["should_build"] = "true"
        outputs["skip_reason"] = "versionCode changed"
        return outputs

    # Finish signal: a push to main. Feature-branch commits stay unbumped.
    if ref in {"refs/heads/main", "main"}:
        outputs["should_bump"] = "true"
        outputs["skip_reason"] = "push to main finished work; bump versionCode, do not build yet"
        return outputs

    outputs["skip_reason"] = "versionCode unchanged"
    return outputs


def bump_pubspec(path: Path = PUBSPEC) -> dict[str, str]:
    text = path.read_text()
    prefix, family, build = parse_family_version(text, str(path))
    family += 1
    build += 1
    outputs = format_outputs(prefix, family, build)
    path.write_text(VERSION_RE.sub(f"version: {outputs['version']}", text, count=1))
    return outputs


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command")

    sub.add_parser("bump", help="Bump fN and versionCode in mobile/pubspec.yaml")
    sub.add_parser("read", help="Print the current family version without changing it")

    changed = sub.add_parser("changed", help="Report whether versionCode changed")
    changed.add_argument("--before", default="", help="Previous commit SHA on this ref")

    decide_parser = sub.add_parser("decide", help="Decide whether to build and/or bump")
    decide_parser.add_argument("--event", default=os.environ.get("GITHUB_EVENT_NAME", "push"))
    decide_parser.add_argument("--ref", default=os.environ.get("GITHUB_REF", ""))
    decide_parser.add_argument("--before", default=os.environ.get("GITHUB_BEFORE", ""))
    decide_parser.add_argument(
        "--message",
        default=os.environ.get("HEAD_COMMIT_MESSAGE", ""),
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    command = args.command or "bump"

    try:
        if command == "bump":
            print_outputs(bump_pubspec())
            return 0
        if command == "read":
            prefix, family, build = parse_family_version(read_pubspec_text())
            print_outputs(format_outputs(prefix, family, build))
            return 0
        if command == "changed":
            changed, current, previous = version_code_changed(args.before)
            print_outputs(
                {
                    "version_code": str(current),
                    "previous_version_code": "" if previous is None else str(previous),
                    "version_code_changed": "true" if changed else "false",
                }
            )
            return 0
        if command == "decide":
            print_outputs(
                decide(
                    event_name=args.event,
                    ref=args.ref,
                    before=args.before,
                    message=args.message,
                )
            )
            return 0
    except (VersionParseError, FileNotFoundError, OSError) as exc:
        print(str(exc), file=sys.stderr)
        return 1

    parser.error(f"unknown command {command}")
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
