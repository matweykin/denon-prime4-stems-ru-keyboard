import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.ui.preferences.hasXFaderCutIn
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Точка срабатывания справа") : "Точка срабатывания справа")
        prop: Planck.getProperty("/Client/Preferences/XFaderCutInRight")
        reversed: true
        reversedColor: true
    }
}
