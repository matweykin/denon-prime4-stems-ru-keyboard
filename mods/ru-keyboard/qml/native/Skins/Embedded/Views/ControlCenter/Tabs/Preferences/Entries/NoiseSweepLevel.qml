import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property SweepFxViewInterface view: PlanckGUI.views.sweepFxSettings
    readonly property XYFxSettingsViewInterface xyFxView: PlanckGUI.views.xyFxSettingsView
    readonly property bool hasNoiseSweep: Config.audio.fx.sweepFx.hasNoiseSweep
    active: (view && hasNoiseSweep) || (Config.device.hasQuadPads && xyFxView && !Config.ui.hasSweepFxSelectionPopup)
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Громкость FX Noise") : "Громкость FX Noise")
        sliderValue: hasNoiseSweep ? view.noiseSweepLevel : xyFxView.xyFxNoiseLevel
        sliderValueText: hasNoiseSweep ? view.noiseSweepLevelText : xyFxView.xyFxNoiseLevelText
        onSliderMoved: {
            if (hasNoiseSweep) {
                view.noiseSweepLevel = value
            }
            if (xyFxView) {
                xyFxView.xyFxNoiseLevel = value
            }
        }
    }
}
