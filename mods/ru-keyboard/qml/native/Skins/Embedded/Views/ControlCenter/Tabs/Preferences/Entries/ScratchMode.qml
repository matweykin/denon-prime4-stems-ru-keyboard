import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.deck.hasSmartScratch
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Режим Scratch по умолчанию") : "Режим Scratch по умолчанию")
        prop: Planck.getProperty("/Client/Preferences/DefaultScratchMode")
    }
}
