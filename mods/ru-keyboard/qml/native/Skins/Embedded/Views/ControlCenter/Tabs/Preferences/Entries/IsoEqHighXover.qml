import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.ui.preferences.hasEQXO
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Частота раздела верхней полосы ISO EQ") : "Частота раздела верхней полосы ISO EQ")
        prop: Planck.getProperty("/Client/Preferences/EQHighXO")
    }
}
