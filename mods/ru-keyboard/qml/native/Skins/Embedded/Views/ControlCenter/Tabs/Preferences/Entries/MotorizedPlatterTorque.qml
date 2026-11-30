import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasSoftwareTorqueControl
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Крутящий момент двигателя") : "Крутящий момент двигателя")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/MotorizedPlatterTorque")
    }
}
