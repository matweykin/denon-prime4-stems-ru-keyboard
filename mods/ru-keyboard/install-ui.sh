#!/bin/sh
# Reversibly replaces only the audited EngineX English QML pack's large main
# window. Small QML resources use the Mod Hub's normal, backed-up overlay.
set -eu

MOD=${ENGINEX_MOD_DIR:?Mod Hub did not provide the mod directory}
UI=${ENGINEX_UI_ROOT:-/data/enginex/ui}
DEST="$UI/packs/en/Skins/Embedded/EmbeddedMain.qml"
PATCH="$MOD/native-pack/Skins/Embedded/EmbeddedMain.qml"
HASHES="$MOD/native-pack/hashes.txt"
OVERLAY="$UI/mods-overlay/Skins/Embedded/EmbeddedMain.qml"
BACKUP="$UI/ru-keyboard-backup"
ACTION=${ENGINEX_MOD_ACTION:-start}

if [ -e "$OVERLAY" ]; then
    echo "ru-keyboard: another mod overlays EmbeddedMain.qml; refusing to overwrite it" >&2
    exit 1
fi
if [ ! -f "$DEST" ] || [ ! -f "$PATCH" ] || [ ! -f "$HASHES" ]; then
    echo "ru-keyboard: expected EngineX English UI pack or patch file is missing" >&2
    exit 1
fi

ORIGINAL=$(sed -n 's/^original=//p' "$HASHES")
TRANSLATED=$(sed -n 's/^translated=//p' "$HASHES")
if [ "${#ORIGINAL}" -ne 64 ] || [ "${#TRANSLATED}" -ne 64 ]; then
    echo "ru-keyboard: invalid resource hash manifest" >&2
    exit 1
fi
hash_file() { sha256sum < "$1" | cut -d ' ' -f 1; }

case "$ACTION" in
start)
    current=$(hash_file "$DEST")
    if [ "$current" = "$TRANSLATED" ]; then exit 0; fi
    if [ "$current" != "$ORIGINAL" ]; then
        echo "ru-keyboard: EngineX UI resource does not match supported 5.3.0.5-r1 base; no file changed" >&2
        exit 1
    fi
    mkdir -p "$BACKUP"
    backup="$BACKUP/EmbeddedMain.qml"
    if [ -f "$backup" ] && [ "$(hash_file "$backup")" != "$ORIGINAL" ]; then
        echo "ru-keyboard: existing backup does not match the supported UI; no file changed" >&2
        exit 1
    fi
    if [ ! -f "$backup" ]; then
        cp "$DEST" "$backup.tmp"
        mv -f "$backup.tmp" "$backup"
    fi
    if [ "$(hash_file "$backup")" != "$ORIGINAL" ]; then
        echo "ru-keyboard: failed to verify the original UI backup" >&2
        exit 1
    fi
    cp "$PATCH" "$DEST.tmp"
    if [ "$(hash_file "$DEST.tmp")" != "$TRANSLATED" ]; then
        rm -f "$DEST.tmp"
        echo "ru-keyboard: translated resource hash mismatch" >&2
        exit 1
    fi
    mv -f "$DEST.tmp" "$DEST"
    ;;
stop)
    current=$(hash_file "$DEST")
    if [ "$current" = "$ORIGINAL" ]; then
        rm -rf "$BACKUP"
        exit 0
    fi
    if [ "$current" != "$TRANSLATED" ] || [ ! -f "$BACKUP/EmbeddedMain.qml" ] || [ "$(hash_file "$BACKUP/EmbeddedMain.qml")" != "$ORIGINAL" ]; then
        echo "ru-keyboard: resource changed after install; kept it and the original backup for recovery" >&2
        exit 1
    fi
    cp "$BACKUP/EmbeddedMain.qml" "$DEST.tmp"
    mv -f "$DEST.tmp" "$DEST"
    rm -rf "$BACKUP"
    ;;
*)
    echo "ru-keyboard: unknown lifecycle action" >&2
    exit 2
    ;;
esac
