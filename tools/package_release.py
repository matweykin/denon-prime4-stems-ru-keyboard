#!/usr/bin/env python3
"""Build the Mod Hub archive and its checksum."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EPOCH = (2020, 1, 1, 0, 0, 0)

def main():
    from build_mod import build
    dist = ROOT / "dist"
    mod = build(ROOT / "work/qrc", dist)
    hashes = []
    legacy = [dist / "ru-keyboard-0.1.0.tar.gz", dist / "ru-keyboard-0.1.1.tar.gz"]
    for path in (*[p for p in legacy if p.is_file()], mod):
        hashes.append(f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}")
    (dist / "SHA256SUMS.txt").write_text("\n".join(hashes) + "\n")

if __name__ == "__main__":
    main()
