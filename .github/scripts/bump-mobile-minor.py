#!/usr/bin/env python3
"""Bump the Flutter app minor version and Android/iOS build number."""

from __future__ import annotations

import re
import sys
from pathlib import Path

PUBSPEC = Path(__file__).resolve().parents[2] / "mobile" / "pubspec.yaml"
VERSION_RE = re.compile(r"^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$", re.M)


def main() -> int:
    text = PUBSPEC.read_text()
    match = VERSION_RE.search(text)
    if not match:
        print(f"Could not parse version in {PUBSPEC}", file=sys.stderr)
        return 1

    major, minor, _patch, build = (int(part) for part in match.groups())
    minor += 1
    build += 1
    version_name = f"{major}.{minor}.0"
    version = f"{version_name}+{build}"

    PUBSPEC.write_text(VERSION_RE.sub(f"version: {version}", text, count=1))
    print(f"version_name={version_name}")
    print(f"version_code={build}")
    print(f"version={version}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
