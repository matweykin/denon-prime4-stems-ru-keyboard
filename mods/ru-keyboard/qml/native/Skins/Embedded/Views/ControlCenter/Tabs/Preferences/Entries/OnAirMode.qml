import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasOnAirMode
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Режим On Air") : "Режим On Air")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/OnAirMode")
    }
}
