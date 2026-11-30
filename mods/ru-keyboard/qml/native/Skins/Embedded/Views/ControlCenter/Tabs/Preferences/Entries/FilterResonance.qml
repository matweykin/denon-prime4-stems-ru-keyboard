import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property SweepFxViewInterface view: PlanckGUI.views.sweepFxSettings
    active: view && Config.audio.fx.hasDualFilterResonance && !Config.ui.hasSweepFxSelectionPopup
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Резонанс Filter") : "Резонанс Filter")
        sliderValue: view.filterResonance
        sliderValueText: view.filterResonanceText
        onSliderMoved: view.filterResonance = value
    }
}
