#!/usr/bin/env python3
"""Register stock keyboard fixtures, optionally overlaid by the local mod."""
import json
import os
from pathlib import Path
import subprocess
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parents[1]
stock = ROOT / 'work/qrc'
paths = {}
for source in (stock / 'QtQuick/VirtualKeyboard').rglob('*'):
    if source.is_file():
        paths[source.relative_to(stock).as_posix()] = source
wrapper = 'Skins/Embedded/Items/Keyboard.qml'
paths[wrapper] = stock / wrapper
manifest = json.loads((ROOT / 'mods/ru-keyboard/mod.json').read_text())
# Refuse a different vendor UI even in a desktop fixture.
checksums = json.loads((ROOT / 'mods/ru-keyboard/upstream-sha256.json').read_text())
import hashlib
for rel, checksum in checksums.items():
    if hashlib.sha256((stock / rel).read_bytes()).hexdigest() != checksum:
        raise SystemExit('Unexpected stock fixture: ' + rel)
if os.environ.get('TEST_STOCK') != '1':
    for source, target in manifest['qmlFiles'].items():
        paths[target] = ROOT / 'mods/ru-keyboard' / source
entries = ''.join(
    '<file alias="' + escape(alias, {'"': '&quot;'}) + '">' +
    escape(str(source)) + '</file>'
    for alias, source in sorted(paths.items())
)
qrc = ROOT / 'work/keyboard-test.qrc'
qrc.write_text('<RCC><qresource prefix="/">' + entries + '</qresource></RCC>')
subprocess.run([
    str(ROOT / '.venv/bin/pyside6-rcc'), '--binary', str(qrc),
    '-o', str(ROOT / 'work/keyboard-test.rcc'),
], check=True)
