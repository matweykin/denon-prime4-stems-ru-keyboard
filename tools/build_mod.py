#!/usr/bin/env python3
"""Build a deterministic Mod Hub archive after checking the exact UI base."""
import argparse
import gzip
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import tarfile

ROOT = Path(__file__).resolve().parents[1]

def build(stock, dest):
    source = ROOT/'mods/ru-keyboard'
    expected = json.loads((source/'upstream-sha256.json').read_text())
    for rel, checksum in expected.items():
        p = stock/rel
        if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest() != checksum:
            raise ValueError('Incompatible/missing stock UI source: ' + rel)
    manifest = json.loads((source/'mod.json').read_text())
    if manifest.get('script'):
        raise ValueError('This mod must stay declarative QML only')
    for src, dst in manifest['qmlFiles'].items():
        for name in [src, dst]:
            p = PurePosixPath(name)
            if p.is_absolute() or '..' in p.parts or '\\' in name:
                raise ValueError('Unsafe mapping: ' + name)
        if dst not in expected or not (source/src).is_file():
            raise ValueError('Unexpected/missing mapped resource: ' + dst)
        text = (source/src).read_text(encoding='utf-8')
        if not text or len(text.encode()) > 512*1024:
            raise ValueError('Invalid QML size')
    files = sorted(p for p in source.rglob('*') if p.is_file())
    archive = io.BytesIO()
    with gzip.GzipFile(fileobj=archive, mode='wb', filename='', mtime=0) as gz:
        with tarfile.open(fileobj=gz, mode='w', format=tarfile.USTAR_FORMAT) as tar:
            for p in files:
                content = p.read_bytes()
                info = tarfile.TarInfo(str(p.relative_to(source)))
                info.size = len(content); info.mode = 0o644; info.mtime = 0
                tar.addfile(info, io.BytesIO(content))
    blob = archive.getvalue()
    dest.mkdir(parents=True, exist_ok=True)
    target = dest/f"{manifest['id']}-{manifest['version']}.tar.gz"
    target.write_bytes(blob)
    sha = hashlib.sha256(blob).hexdigest()
    (dest/'SHA256SUMS.txt').write_text(f'{sha}  {target.name}\n')
    print(f'{target}: {len(blob)} bytes; SHA-256 {sha}')
    return target

if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--stock-qrc', type=Path, default=ROOT/'work/qrc')
    ap.add_argument('--out', type=Path, default=ROOT/'dist')
    a = ap.parse_args()
    build(a.stock_qrc, a.out)
