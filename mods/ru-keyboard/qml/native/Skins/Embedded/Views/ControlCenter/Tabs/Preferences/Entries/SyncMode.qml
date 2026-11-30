import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Режим Sync") : "Режим Sync")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/SyncMode")
}
