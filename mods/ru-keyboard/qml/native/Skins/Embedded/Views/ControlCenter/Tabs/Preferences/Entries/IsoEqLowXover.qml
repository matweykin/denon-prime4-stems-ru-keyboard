import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.ui.preferences.hasEQXO
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Частота раздела нижней полосы ISO EQ") : "Частота раздела нижней полосы ISO EQ")
        prop: Planck.getProperty("/Client/Preferences/EQLowXO")
    }
}
