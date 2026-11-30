import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Квантизация Cue / Loop") : "Квантизация Cue / Loop")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/QuantizeToGrid")
    entryWidth: PrefsComponentSizes.ListEntryButton.Smaller
}
