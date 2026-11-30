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
    if manifest.get('script') != 'install-ui.sh' or not (source/'install-ui.sh').is_file():
        raise ValueError('The reversible native UI pack installer is missing')
    inventory_path = source/'translations/native-map.json'
    if not inventory_path.is_file():
        raise ValueError('Build native Russian resources first with tools/build_russian_ui.py')
    inventory = json.loads(inventory_path.read_text())
    for rel, target in inventory['resources'].items():
        if rel in manifest['qmlFiles']:
            raise ValueError('Unexpected duplicate QML mapping: ' + rel)
        manifest['qmlFiles'][rel] = target
    large = inventory.get('largeResource')
    if not large or large['path'] != 'Skins/Embedded/EmbeddedMain.qml':
        raise ValueError('The large EngineX main QML overlay was not built')
    large_path = source/'native-pack/Skins/Embedded/EmbeddedMain.qml'
    large_bytes = large_path.read_bytes()
    if hashlib.sha256(large_bytes).hexdigest() != large['outputSha256']:
        raise ValueError('The generated large main-window resource changed')
    hashes = (source/'native-pack/hashes.txt').read_text()
    if f"original={large['sourceSha256']}\ntranslated={large['outputSha256']}\n" != hashes:
        raise ValueError('Native pack install hashes do not match the build inventory')
    for src, dst in manifest['qmlFiles'].items():
        for name in [src, dst]:
            p = PurePosixPath(name)
            if p.is_absolute() or '..' in p.parts or '\\' in name:
                raise ValueError('Unsafe mapping: ' + name)
        if (dst not in expected and dst not in inventory['sourceSha256']) or not (source/src).is_file():
            raise ValueError('Unexpected/missing mapped resource: ' + dst)
        text = (source/src).read_text(encoding='utf-8')
        if not text or len(text.encode()) > 512*1024:
            raise ValueError('Invalid QML size')
        if dst in inventory['sourceSha256']:
            checksum = hashlib.sha256((source/src).read_bytes()).hexdigest()
            if inventory['outputSha256'].get(dst) != checksum:
                raise ValueError('Generated translation resource changed: ' + dst)
    manifest_bytes = json.dumps(manifest, ensure_ascii=False, indent=2).encode('utf-8') + b'\n'
    if len(manifest_bytes) > 64*1024:
        raise ValueError('Generated manifest exceeds Mod Hub 64 KiB limit')
    files = sorted(p for p in source.rglob('*') if p.is_file() and p.name != 'mod.json')
    archive = io.BytesIO()
    with gzip.GzipFile(fileobj=archive, mode='wb', filename='', mtime=0) as gz:
        with tarfile.open(fileobj=gz, mode='w', format=tarfile.USTAR_FORMAT) as tar:
            archive_files = [(p.relative_to(source).as_posix(), p.read_bytes()) for p in files]
            archive_files.append(('mod.json', manifest_bytes))
            for name, content in sorted(archive_files):
                info = tarfile.TarInfo(name)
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
