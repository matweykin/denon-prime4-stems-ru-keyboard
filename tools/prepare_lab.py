#!/usr/bin/env python3
"""Extract verified PRIME4 5.3.0 keyboard fixtures without executing firmware.

Needs the unmodified upstream packer at EngineX-OS/tools/az01-packer.
This is an extractor, not a firmware patcher or flasher.
"""
import argparse
import hashlib
import json
import lzma
from pathlib import Path, PurePosixPath
import struct
import sys
import tempfile
import zlib

from dissect.extfs import ExtFS
import zstandard

ROOT = Path(__file__).resolve().parents[1]
IMAGE_SHA256 = '8e49313be0ef338d5452631c5772ee5b1d72e076cae65bf69a6df8b5b210029f'
ENGINE_SHA256 = '51dd0cc10bcfae46edf4e94e889facd0a510785f1cbcb91d6cacb604b5283b1a'
# Audited static Qt rcc v3 tree/names/data arrays in this exact ARM ELF.
# Bounds, hashes, flags, paths and decompressed sizes are checked below.
TABLES = [
    (0x220DD40, 0x220DA18, 0x2213870),  # EngineOS styles and SVGs
    (0x220EA58, 0x220E980, 0x220DF50),  # EngineOS en_US layouts
    (0x25890B8, 0x257A258, 0x22B25A8), # Embedded UI (only wrapper retained)
]


def digest(data):
    return hashlib.sha256(data).hexdigest()


def extract_table(blob, offsets):
    tree, names, data = offsets
    seen = set()
    def take(off, count):
        if off < 0 or count < 0 or off + count > len(blob):
            raise ValueError('Resource outside ELF bounds')
        return blob[off:off + count]
    def u16(off):
        return struct.unpack('>H', take(off, 2))[0]
    def u32(off):
        return struct.unpack('>I', take(off, 4))[0]
    def visit(node, prefix, depth=0):
        if depth > 32 or node in seen or node > 100000:
            raise ValueError('Cyclic/oversized resource tree')
        seen.add(node)
        entry = tree + 22 * node
        flags = u16(entry + 4)
        if flags & ~7:
            raise ValueError('Unknown resource flags')
        path = prefix
        if node:
            off = names + u32(entry)
            name = take(off + 6, 2 * u16(off)).decode('utf-16-be')
            if not name or name in ('.', '..') or '/' in name or '\\' in name:
                raise ValueError('Unsafe resource name')
            path = prefix / name
        if flags & 2:
            count, first = u32(entry + 6), u32(entry + 10)
            if count > 20000:
                raise ValueError('Oversized directory')
            for child in range(first, first + count):
                yield from visit(child, path, depth + 1)
        else:
            off = data + u32(entry + 10)
            length = u32(off)
            if length > 16 * 1024**2:
                raise ValueError('Oversized resource')
            payload = take(off + 4, length)
            if flags & 1:
                expected = struct.unpack('>I', payload[:4])[0]
                payload = zlib.decompress(payload[4:])
                if len(payload) != expected:
                    raise ValueError('Invalid qCompress size')
            elif flags & 4:
                payload = zstandard.ZstdDecompressor().decompress(payload, max_output_size=16 * 1024**2)
            if len(payload) > 16 * 1024**2:
                raise ValueError('Oversized decoded resource')
            yield path, payload
    yield from visit(0, PurePosixPath())


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('image', type=Path)
    ap.add_argument('--upstream', type=Path, default=ROOT / 'EngineX-OS')
    ap.add_argument('--out', type=Path, default=ROOT / 'work/qrc')
    args = ap.parse_args()
    wire = args.image.read_bytes()
    if digest(wire) != IMAGE_SHA256:
        raise SystemExit('Unrecognized firmware: only audited official PRIME4 5.3.0 is supported')
    sys.path.insert(0, str(args.upstream / 'tools/az01-packer'))
    from az01_packer import Image
    container = Image(wire)  # Also validates container partition hashes.
    with tempfile.TemporaryFile() as disk:
        disk.write(lzma.decompress(container.payload()))
        disk.seek(0)
        engine = ExtFS(disk).get('/usr/Engine/Engine').open().read()
    if digest(engine) != ENGINE_SHA256:
        raise SystemExit('Engine ELF does not match the audited base')
    files = {}
    for table in TABLES:
        for rel, payload in extract_table(engine, table):
            if not (str(rel).startswith('QtQuick/VirtualKeyboard/') or
                    str(rel) == 'Skins/Embedded/Items/Keyboard.qml'):
                continue
            files[str(rel)] = payload
    expected = json.loads((ROOT / 'mods/ru-keyboard/upstream-sha256.json').read_text())
    for rel, checksum in expected.items():
        if rel not in files or digest(files[rel]) != checksum:
            raise SystemExit('Keyboard source mismatch: ' + rel)
    for rel, payload in files.items():
        target = args.out / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payload)
    print(f'Extracted {len(files)} verified keyboard/style fixtures to {args.out}')
    print('No firmware was executed or modified.')

if __name__ == '__main__':
    main()
