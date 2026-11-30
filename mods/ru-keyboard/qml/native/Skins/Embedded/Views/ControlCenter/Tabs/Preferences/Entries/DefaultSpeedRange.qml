import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Диапазон скорости по умолчанию") : "Диапазон скорости по умолчанию")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/DefaultSpeedRange")
    entryWidth: PrefsComponentSizes.ListEntryButton.Smaller
}
