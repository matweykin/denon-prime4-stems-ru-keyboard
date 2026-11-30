import QtQuick 2.12
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry

    required property MicFxViewInterface controller

    active: controller && controller.micFxAmountVisible
    sourceComponent: ElementsSettings.SliderEntry {
        label: (Math.scI18n ? Math.scI18n.t("Уровень Mic FX") : "Уровень Mic FX")
        sliderValue: entry.controller.micFxAmount
        sliderValueText: entry.controller.micFxAmountText
        onSliderMoved: value => (entry.controller.micFxAmount = value)
    }
}
