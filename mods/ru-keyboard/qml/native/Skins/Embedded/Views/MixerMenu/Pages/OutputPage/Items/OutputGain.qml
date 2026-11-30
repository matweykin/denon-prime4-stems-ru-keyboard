import QtQuick 2.15
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry
    objectName: "MixerMenu_OutputGain_Slider"
    active: Config.audio.hasOutputGainSlider

    required property MixerMenuOutputPage controller

    sourceComponent: ElementsSettings.SliderEntry {
        id: sliderEntry
        label: (Math.scI18n ? Math.scI18n.t("Усиление Main Out") : "Усиление Main Out")

        sliderValue: controller.outputGainSliderValue
        from: 0
        to: 10

        sliderValueText: controller.outputGainValueText
        onSliderMoved: controller.outputGainSliderValue = sliderValue
    }
}
