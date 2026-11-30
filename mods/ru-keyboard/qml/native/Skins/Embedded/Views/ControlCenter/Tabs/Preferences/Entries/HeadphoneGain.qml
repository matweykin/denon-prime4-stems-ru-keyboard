import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.ui.preferences.hasHeadphoneGain
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Уровень наушников") : "Уровень наушников")
        prop: Planck.getProperty("/Client/Preferences/HeadphoneGain")
    }
}
