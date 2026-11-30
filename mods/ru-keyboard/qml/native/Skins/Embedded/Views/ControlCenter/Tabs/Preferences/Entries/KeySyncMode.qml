import QtQuick 2.15
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    readonly property bool hasKeySync: Config.audio.deck.hasKeySync

    active: hasKeySync
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Режим синхронизации тональности") : "Режим синхронизации тональности")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/KeySyncMode")
    }
}
