#!/usr/bin/env python3
"""Bump the family build number and Android/iOS versionCode.

Version names look like 3.4.3-pu4-f1:
  3.4.3  PixelUnion / Immich base
  pu4    PixelUnion tag
  f1     family build on that base

The PixelUnion prefix is left unchanged. Only fN and the build number rise.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

PUBSPEC = Path(__file__).resolve().parents[2] / "mobile" / "pubspec.yaml"
VERSION_RE = re.compile(
    r"^version:\s*(\d+\.\d+\.\d+-pu\d+-f)(\d+)\+(\d+)[ \t]*$",
    re.M,
)


def main() -> int:
    text = PUBSPEC.read_text()
    match = VERSION_RE.search(text)
    if not match:
        print(
            f"Could not parse family version in {PUBSPEC}. "
            "Expected version: <base>-pu<n>-f<n>+<versionCode>",
            file=sys.stderr,
        )
        return 1

    prefix, family, build = match.group(1), int(match.group(2)), int(match.group(3))
    family += 1
    build += 1
    version_name = f"{prefix}{family}"
    version = f"{version_name}+{build}"

    PUBSPEC.write_text(VERSION_RE.sub(f"version: {version}", text, count=1))
    print(f"version_name={version_name}")
    print(f"version_code={build}")
    print(f"version={version}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
