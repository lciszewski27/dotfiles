#!/usr/bin/env python3
"""Clipboard-history writer for the Quickshell launcher.

Started by wl-paste --watch: every new selection is piped to this script's
stdin. Only non-empty UTF-8 text is stored (newest first, JSON lines, at
most 100 entries). Copies marked sensitive by the source application arrive
with CLIPBOARD_STATE != "data" and are never written to disk.
"""

import json
import os
import sys
import time

LIMIT = 100
MAX_CHARS = 50_000


def main() -> int:
    if os.environ.get("CLIPBOARD_STATE", "data") != "data":
        return 0
    if len(sys.argv) < 2:
        return 0

    raw = sys.stdin.buffer.read()
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError:
        return 0

    text = text.rstrip("\r\n")
    if not text.strip():
        return 0
    if len(text) > MAX_CHARS:
        text = text[:MAX_CHARS]

    path = sys.argv[1]
    directory = os.path.dirname(path)
    if directory:
        os.makedirs(directory, mode=0o700, exist_ok=True)

    entries = []
    try:
        with open(path, encoding="utf-8") as handle:
            for line in handle:
                line = line.strip()
                if not line:
                    continue
                try:
                    entry = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if isinstance(entry, dict) and isinstance(entry.get("text"), str):
                    entries.append(entry)
    except FileNotFoundError:
        pass

    if entries and entries[0]["text"] == text:
        return 0

    entries = [e for e in entries if e["text"] != text]
    entries.insert(0, {"text": text, "timestamp": int(time.time())})
    entries = entries[:LIMIT]

    tmp_path = path + ".tmp"
    fd = os.open(tmp_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        if directory:
            os.chmod(directory, 0o700)
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            for entry in entries:
                handle.write(json.dumps(entry, ensure_ascii=False) + "\n")
    except BaseException:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise
    os.replace(tmp_path, path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
