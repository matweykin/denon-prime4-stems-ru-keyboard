import QtQuick 2.12
import EngineOS.UI.Controls 1.0
import "Base"

CCConditionalEntry {
    active: Planck.bluetooth
    sourceComponent: CCSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Громкость Bluetooth-устройства") : "Громкость Bluetooth-устройства")
        value: pressed ? visualPosition : Planck.bluetooth.volume
        onMoved: Planck.bluetooth.volume = value
        stepSize: 0.1
        snapMode: Slider.SnapAlways
        leftHintComponent: Item {}
        rightHintComponent: Item {}
    }
}
