import QtQuick 2.12
import QtQuick.Controls 2.5
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasAutoLoop
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Шаг Beat Jump по умолчанию") : "Шаг Beat Jump по умолчанию")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/DefaultBeatJump")
        entryWidth: PrefsComponentSizes.ListEntryButton.Smaller
    }
}
