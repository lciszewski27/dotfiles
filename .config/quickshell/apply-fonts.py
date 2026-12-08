#!/usr/bin/env python3
"""Apply shell font families to the Matugen quickshell template.

Usage: apply-fonts.py <template-path> <ui-family> <mono-family>

Empty family arguments leave that line untouched. The template is rewritten
atomically; the caller re-runs matugen (via WallpaperState.apply) so the
generated Theme.qml picks the new families up on the next reload.
"""

import os
import re
import sys


def qml_escape(value: str) -> str:
    return value.replace("\\", "\\\\").replace('"', '\\"')


def replace_font(text: str, prop: str, family: str) -> str:
    if not family:
        return text
    pattern = re.compile(r'(readonly property string ' + prop + r':\s*")[^"]*(")')
    return pattern.sub(lambda m: m.group(1) + qml_escape(family) + m.group(2), text, count=1)


def main() -> int:
    if len(sys.argv) < 4:
        return 2
    path, ui_family, mono_family = sys.argv[1], sys.argv[2], sys.argv[3]
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    text = replace_font(text, "fontUi", ui_family)
    text = replace_font(text, "fontMono", mono_family)
    tmp_path = path + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as handle:
        handle.write(text)
    os.replace(tmp_path, path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
