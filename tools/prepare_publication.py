#!/usr/bin/env python3
"""Export an explicit public-source snapshot; never copy local installation data."""
from pathlib import Path
import argparse
import hashlib
import json
import shutil
import tarfile

ROOT = Path(__file__).resolve().parents[1]
FILES = ['README.md', 'INSTALL.md', 'VALIDATION.md', 'DEVELOPMENT.md',
         'CHANGELOG.md', 'LICENSE', 'THIRD_PARTY_NOTICES.md', 'requirements-lab.txt', '.gitignore',
         'dist/SHA256SUMS.txt', 'dist/ru-keyboard-0.1.0.tar.gz',
         'dist/ru-keyboard-0.1.1.tar.gz', 'dist/ru-keyboard-0.2.0.tar.gz',
         'previews/ru-keyboard.png']
DIRS = ['mods/ru-keyboard', 'tests', 'tools']


def export(destination):
    if destination.exists():
        raise SystemExit('Destination exists; choose a new directory')
    destination.mkdir(parents=True)
    paths = {ROOT / rel for rel in FILES}
    for rel in DIRS:
        paths.update(p for p in (ROOT/rel).rglob('*')
                     if p.is_file() and '__pycache__' not in p.parts
                     and p.suffix != '.pyc')
    for source in sorted(paths):
        if source.is_symlink():
            raise SystemExit('Refusing a symlink: ' + str(source))
        target = destination/source.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
    # Auditable allowlist: operational logs, device photos, original firmware,
    # extracted vendor resources and the working Git history are never exported.
    source_inventory = {str(p.relative_to(destination)): hashlib.sha256(p.read_bytes()).hexdigest()
                        for p in sorted(destination.rglob('*')) if p.is_file()}
    (destination/'SOURCE-SHA256.json').write_text(json.dumps(source_inventory, indent=2)+'\n')
    with tarfile.open(destination/'dist/ru-keyboard-0.2.0.tar.gz') as archive:
        for item in archive.getmembers():
            if not item.isfile() or Path(item.name).is_absolute() or '..' in Path(item.name).parts:
                raise SystemExit('Unexpected archive entry')
            body = archive.extractfile(item).read()
            if item.name == 'mod.json':
                packed = json.loads(body)
                base = json.loads((destination/'mods/ru-keyboard/mod.json').read_text())
                resource_map = json.loads((destination/'mods/ru-keyboard/translations/native-map.json').read_text())
                expected = dict(base['qmlFiles'])
                expected.update(resource_map['resources'])
                if any(packed.get(k) != base.get(k) for k in ('id', 'version', 'author', 'category', 'name', 'description', 'license', 'script', 'homepage')) or packed.get('qmlFiles') != expected:
                    raise SystemExit('Generated Mod Hub manifest differs from source and resource map')
            elif body != (destination/'mods/ru-keyboard'/item.name).read_bytes():
                raise SystemExit('Archive differs from public source: ' + item.name)
    print(f'Exported {len(source_inventory)} files; Mod Hub archive matches public source')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('destination', type=Path)
    export(parser.parse_args().destination.resolve())
