import UIKit.Elements.Settings 1.0 as ElementsSettings
import UIKit.Icons 1.0 as UIKitIcons
import Planck 1.0

ElementsSettings.SliderEntry {
    objectName: "XfaderContour"

    required property MixerMenuCrossfaderPage controller

    bipolar: true
    label: (Math.scI18n ? Math.scI18n.t("Кривая кроссфейдера") : "Кривая кроссфейдера")
    sliderValue: controller.crossfaderCurvePosition
    from: controller.minCurvePosition
    to: controller.maxCurvePosition
    onSliderMoved: value => (controller.crossfaderCurvePosition = value)
    leftIcon: UIKitIcons.CrossfaderFade {}
    rightIcon: UIKitIcons.CrossfaderCut {}
}
