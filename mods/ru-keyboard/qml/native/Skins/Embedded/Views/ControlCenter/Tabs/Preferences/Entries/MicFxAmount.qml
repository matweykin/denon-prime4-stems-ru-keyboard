import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    property MicFxViewInterface view
    active: view && view.micFxAmountVisible

    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Уровень Mic FX") : "Уровень Mic FX")
        sliderValue: view.micFxAmount
        sliderValueText: view.micFxAmountText
        onSliderMoved: {
            view.micFxAmount = value
        }
    }
}
