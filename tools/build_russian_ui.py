#!/usr/bin/env python3
"""Create the PRIME 4 Russian UI QML overlays from the audited EngineX release."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import shutil
import sys
import tarfile
import tempfile
import lzma
import io

ROOT = Path(__file__).resolve().parents[1]
IMAGE_SHA256 = "a76b3eaefdb24dab01ec70f2316c0809a6b25d281fa6c03d751437463a1f25e6"
REGEX_METHOD = re.compile(r"\b(?:match|test|replace)\s*\(\s*/")


def sha(data):
    return hashlib.sha256(data).hexdigest()


def has_quote_in_regex(text):
    in_block = False
    for line in text.splitlines():
        if in_block:
            if "*/" in line:
                in_block = False
            continue
        stripped = line.lstrip()
        if stripped.startswith("//"):
            continue
        if "/*" in line:
            before, _, after = line.partition("/*")
            if "*/" not in after:
                in_block = True
            line = before
        match = REGEX_METHOD.search(line)
        if not match:
            continue
        i, in_class = match.end(), False
        while i < len(line):
            c = line[i]
            if c == "\\":
                i += 2
                continue
            if c == "[":
                in_class = True
            elif c == "]":
                in_class = False
            elif c == "/" and not in_class:
                break
            elif c in ('"', "'"):
                return True
            i += 1
    return False


def extract_pack(image_path, out):
    if sha(image_path.read_bytes()) != IMAGE_SHA256:
        raise ValueError("The image is not the audited signed EngineX OS 5.3.0.5-r1 release")
    try:
        from dissect.extfs import ExtFS
        sys.path.insert(0, str(ROOT / "EngineX-OS/tools/az01-packer"))
        from az01_packer import Image
    except ImportError as exc:
        raise RuntimeError("Run with .venv/bin/python; install the pinned extfs dependency") from exc
    with tempfile.TemporaryFile() as disk:
        disk.write(lzma.decompress(Image(image_path.read_bytes()).payload()))
        disk.seek(0)
        packed = ExtFS(disk).get("/usr/share/enginex/ui-packs.tar.xz").open().read()
    tar = tarfile.open(fileobj=io.BytesIO(lzma.decompress(packed)), mode="r:")
    out.mkdir(parents=True, exist_ok=True)
    count = 0
    for member in tar.getmembers():
        prefix = "packs/en/"
        if not member.isfile() or not member.name.startswith(prefix):
            continue
        rel = Path(member.name.removeprefix(prefix))
        if rel.is_absolute() or ".." in rel.parts:
            raise ValueError("Unsafe path in signed UI pack")
        dest = out / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(tar.extractfile(member).read())
        count += 1
    if count < 100:
        raise ValueError("The signed UI pack appears incomplete")
    return count


def load_engine_translator():
    src = ROOT / "EngineX-OS/tools/ui-mod/build_packs.py"
    spec = importlib.util.spec_from_file_location("enginex_build_packs", src)
    if not spec or not spec.loader:
        raise RuntimeError("Missing upstream EngineX UI translation tools")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def build(pack_dir):
    upstream = load_engine_translator()
    mapping = json.loads((ROOT / "mods/ru-keyboard/translations/strings.en-ru.json").read_text())
    source_hashes, output_hashes = {}, {}
    target_map = {}
    skipped, large_resource = [], None
    changed = []
    skip = upstream.compared_strings(pack_dir)
    for src in sorted(pack_dir.rglob("*.qml")):
        rel = src.relative_to(pack_dir).as_posix()
        if not (rel.startswith(upstream.TRANSLATED) or rel in upstream.TRANSLATED_FILES) or "/Demo/" in rel:
            continue
        before = src.read_text(encoding="utf-8")
        after = upstream.translate(before, mapping, skip, live=False)
        if rel == "Skins/Embedded/Views/WifiSelect/WifiLoginDialog.qml":
            old_prompt = ' + name + "\'"'
            new_prompt = ' + name + "»"'
            if after.count(old_prompt) != 1 or 'Math.scI18n.t("Введите пароль для сети «")' not in after:
                raise ValueError("Wi-Fi password prompt did not match the audited source")
            after = after.replace(old_prompt, new_prompt, 1)
        if after == before:
            continue
        # The current Mod Hub syntax guard tokenizes quotes but not JavaScript
        # regex literals. A quote inside /.../ is valid QML/JS, but that guard
        # would reject the complete resource; preserve the upstream resource.
        if rel != "Skins/Embedded/EmbeddedMain.qml" and has_quote_in_regex(after):
            skipped.append({"path": rel, "reason": "Mod Hub validator mistakes a quote in a JS regular expression for an unterminated string"})
            continue
        if len(after.encode("utf-8")) > 512 * 1024:
            if rel == "Skins/Embedded/EmbeddedMain.qml":
                out_rel = "native-pack/" + rel
                dst = ROOT / "mods/ru-keyboard" / out_rel
                dst.parent.mkdir(parents=True, exist_ok=True)
                content = after.encode("utf-8")
                dst.write_bytes(content)
                large_resource = {
                    "path": rel,
                    "sourceSha256": sha(before.encode("utf-8")),
                    "outputSha256": sha(content),
                }
                changed.append({"path": rel})
            else:
                skipped.append({"path": rel, "reason": "Mod Hub QML source limit is 512 KiB"})
            continue
        out_rel = "qml/native/" + rel
        dst = ROOT / "mods/ru-keyboard" / out_rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        content = after.encode("utf-8")
        dst.write_bytes(content)
        source_hashes[rel] = sha(before.encode("utf-8"))
        output_hashes[rel] = sha(content)
        target_map[out_rel] = rel
        changed.append({"path": rel})
    return source_hashes, output_hashes, target_map, changed, skipped, large_resource


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--image", type=Path, default=ROOT / "work/install-5.3.0.5-r1/PRIME4-5.3.0.5-EngineX-OS-Denon-PRIME-4-JC11-Update.img")
    ap.add_argument("--pack", type=Path, default=ROOT / "work/enginex-packs")
    ap.add_argument("--extract", action="store_true", help="extract the English UI pack from the audited image")
    args = ap.parse_args()
    if args.extract:
        count = extract_pack(args.image, args.pack)
        print(f"Extracted {count} files from the audited EngineX OS 5.3.0.5-r1 UI pack")
    if not (args.pack / "Skins/Embedded/EmbeddedMain.qml").is_file():
        raise SystemExit("UI pack missing; use --extract with the signed release image")
    src_dir = ROOT / "mods/ru-keyboard/qml/native"
    if src_dir.exists():
        shutil.rmtree(src_dir)
    large_dir = ROOT / "mods/ru-keyboard/native-pack"
    if large_dir.exists():
        shutil.rmtree(large_dir)
    before, outputs, qml_map, changed, skipped, large = build(args.pack)
    if not qml_map:
        raise SystemExit("No translatable QML resources found")
    inventory = {
        "base": "EngineX OS 5.3.0.5-r1 / PRIME4 / English UI pack",
        "imageSha256": IMAGE_SHA256,
        "resources": qml_map,
        "sourceSha256": before,
        "outputSha256": outputs,
        "largeResource": large,
        "changedFiles": changed,
        "skipped": skipped,
    }
    (ROOT / "mods/ru-keyboard/translations/native-map.json").write_text(json.dumps(inventory, ensure_ascii=False, indent=2) + "\n")
    if large:
        (large_dir / "hashes.txt").write_text(f"original={large['sourceSha256']}\ntranslated={large['outputSha256']}\n")
    print(f"Built {len(qml_map)} small QML overlays plus the large main-window resource; {len(skipped)} resources skipped")


if __name__ == "__main__":
    main()
