import QtQuick 2.15
import Planck 1.0
import "../../Entries/Base"

PrefsConditionalEntry {
    active: root.useFakeAC
    sourceComponent: SwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Батарея заряжается") : "Батарея заряжается")
        onClicked: root.fakeAC.isCharging = !root.fakeAC.isCharging
        checked: root.fakeAC.isCharging
    }
}
