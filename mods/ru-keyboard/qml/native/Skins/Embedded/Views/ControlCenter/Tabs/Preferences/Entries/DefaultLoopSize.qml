import QtQuick 2.12
import QtQuick.Controls 2.5
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasAutoLoop
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Размер Loop по умолчанию") : "Размер Loop по умолчанию")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/DefaultLoopSize")
        entryWidth: PrefsComponentSizes.ListEntryButton.Smaller
    }
}
