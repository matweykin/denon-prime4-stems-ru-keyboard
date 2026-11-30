import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Диапазон BPM") : "Диапазон BPM")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/BPMRange")
    defaultIndex: 0
    entryWidth: PrefsComponentSizes.ListEntryButton.Smaller
}
