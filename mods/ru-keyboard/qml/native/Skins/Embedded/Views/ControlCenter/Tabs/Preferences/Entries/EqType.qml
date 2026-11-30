import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.ui.preferences.hasEQType
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Тип эквалайзера") : "Тип эквалайзера")
        prop: Planck.getProperty("/Client/Preferences/EQType")
    }
}
