import QtQuick 2.15
import Planck 1.0
import "../../Entries/Base"

PrefsConditionalEntry {
    active: root.useFakeAC
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Питание от батареи") : "Питание от батареи")
        sliderValue: root.fakeAC.batteryPower
        sliderValueText: (root.fakeAC.batteryPower * 100).toFixed(0) + "%"
        onSliderMoved: root.fakeAC.batteryPower = value
    }
}
