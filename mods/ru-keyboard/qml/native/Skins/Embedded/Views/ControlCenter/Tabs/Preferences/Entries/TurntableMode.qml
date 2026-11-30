import QtQuick
import Planck
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasTurntableMode
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Режим винила") : "Режим винила")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/TurntableMode")
    }
}
