import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Допуск фильтра BPM") : "Допуск фильтра BPM")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/BpmTolerance")
    entryWidth: PrefsComponentSizes.ListEntryButton.Smaller
}
