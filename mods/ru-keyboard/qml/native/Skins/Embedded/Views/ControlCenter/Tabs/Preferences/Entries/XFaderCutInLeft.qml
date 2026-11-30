import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.ui.preferences.hasXFaderCutIn
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Точка срабатывания слева") : "Точка срабатывания слева")
        prop: Planck.getProperty("/Client/Preferences/XFaderCutInLeft")
    }
}
