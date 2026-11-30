import QtQuick 2.15
import UIKit.Elements.Settings 1.0 as ElementsSettings
import UIKit.Style 1.0
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry
    objectName: "MainVUMeter"

    required property MixerMenuOutputPage controller

    active: controller && Config.audio.meterPosition === "UserConfigurable"
    sourceComponent: ElementsSettings.RadioSliderEntry {
        label: (Math.scI18n ? Math.scI18n.t("Индикатор уровня Master") : "Индикатор уровня Master")

        activeColor: Style.active01Color
        activeTextColor: Style.fontInverted02Color

        values: entry.controller.mainVUMeterPositions
        currentValue: entry.controller.mainVUMeterSelectedPosition
        onValueSelected: selectedValue => entry.controller.mainVUMeterPositionSelected(selectedValue)
    }
}
