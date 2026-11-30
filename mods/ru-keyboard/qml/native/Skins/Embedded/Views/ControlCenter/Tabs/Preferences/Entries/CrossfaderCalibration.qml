import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property CrossfaderCalibrationInterface view: PlanckGUI.views.crossfaderCalibration
    active: Config.device.hasCrossfaderCalibration && view
    sourceComponent: PrefsButtonEntry {
        text: (Math.scI18n ? Math.scI18n.t("Калибровать кроссфейдер") : "Калибровать кроссфейдер")
        buttonText: (Math.scI18n ? Math.scI18n.t("Калибровать") : "Калибровать")
        onClicked: view.startCalibration()
    }
}
