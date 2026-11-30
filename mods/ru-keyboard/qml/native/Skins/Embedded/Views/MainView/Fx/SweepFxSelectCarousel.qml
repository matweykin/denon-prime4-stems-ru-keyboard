import QtQuick
import QtQuick.Layouts
import Planck
import UIKit.Elements.Settings as ElementsSettings

Loader {
    id: scSweepCarousel
    readonly property bool scTouchOpen: Config.audio.fx.hasNHFx && typeof root !== "undefined" && root.scMixstreamSweepOpen
    active: Config.ui.hasSweepFxSelectionPopup
    sourceComponent: DJFxSelectCarousel {
        id: control
        readonly property SweepFxViewInterface view: PlanckGUI.views.sweepFxSettings
        objectName: "SweepFx_Select_Carousel"
        title: (Math.scI18n ? Math.scI18n.t("Sweep FX") : "Sweep FX")
        visible: view.popup.visible || scSweepCarousel.scTouchOpen
        hasCloseButton: view.popup.hasCloseButton || scSweepCarousel.scTouchOpen
        model: view.popup.entries
        index: view.popup.index
        current: view.popup.current
        onAccepted: result => {
            if (scSweepCarousel.scTouchOpen) {
                // Native model order differs from SweepEffect's wire values.
                // The hold-button adapter has no active selection on a touch
                // tap; write the same native Type property as SweepFxSelect.
                const types = {"Filter": 1, "Wash": 2, "Dub Echo": 3, "Noise": 5, "Filter Roll": 4}
                const type = types[view.popup.entries[result]]
                if (type !== undefined) for (let ch = 1; ch <= 2; ch++) {
                    const p = Planck.getProperty("/Engine/Mixer/Channel" + ch + "/SweepFx/Type")
                    if (p && p.translator) p.translator.unnormalized = type
                }
                root.scMixstreamSweepOpen = false
            } else view.popup.select(result)
        }
        onRejected: {
            if (scSweepCarousel.scTouchOpen) root.scMixstreamSweepOpen = false
            view.popup.abort()
        }
        bottomContentItem: Item {
            // 'maximum' height as if all elements where visible
            //  to avoid the tiles to jump when switching between effects
            height: 230

            readonly property string currentEffect: control.model[view.popup.current]
            readonly property bool isFilterRoll: currentEffect === "Filter Roll"

            ColumnLayout {
                id: layout
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    margins: Math.max(16, (control.width - 780) / 2)
                    bottomMargin: 32
                }
                spacing: 8

                ElementsSettings.ConditionalEntry {
                    active: Config.audio.fx.hasDualFilterResonance
                    sourceComponent: ElementsSettings.SliderEntry {
                        objectName: "SweepFxParamEntry"
                        label: (Math.scI18n ? Math.scI18n.t("Резонанс") : "Резонанс")
                        sliderValue: isFilterRoll ? view.filterRollResonance : view.filterResonance
                        sliderValueText: isFilterRoll ? view.filterRollResonanceText : view.filterResonanceText
                        onSliderMoved: value =>
                            isFilterRoll ? (view.filterRollResonance = value) : (view.filterResonance = value)
                        visible: currentEffect === "Filter" || isFilterRoll
                    }
                }
                ElementsSettings.Separator {
                    visible: Config.audio.fx.hasDualFilterResonance && (currentEffect === "Filter" || isFilterRoll)
                }
                ElementsSettings.ConditionalEntry {
                    active: Config.ui.preferences.hasFilterExtremeType
                    sourceComponent: ElementsSettings.ListEntry {
                        objectName: "SweepFxParamEntry"
                        label: (Math.scI18n ? Math.scI18n.t("Тип крайнего значения") : "Тип крайнего значения")
                        values: isFilterRoll ? view.filterRollExtremeTypes : view.filterExtremeTypes
                        currentValues: isFilterRoll ? view.filterRollExtremeType : view.filterExtremeType
                        onValueSelected: selectedValue =>
                            isFilterRoll
                                ? (view.filterRollExtremeType = values[selectedValue])
                                : (view.filterExtremeType = values[selectedValue])
                        visible: currentEffect === "Filter" || isFilterRoll
                    }
                }
                ElementsSettings.ConditionalEntry {
                    active: Config.audio.fx.sweepFx.hasNoiseSweep && currentEffect === "Noise"
                    sourceComponent: ElementsSettings.SliderEntry {
                        objectName: "SweepFxParamEntry"
                        label: (Math.scI18n ? Math.scI18n.t("Громкость") : "Громкость")
                        sliderValue: view.noiseSweepLevel
                        sliderValueText: view.noiseSweepLevelText
                        onSliderMoved: value => (view.noiseSweepLevel = value)
                        visible: currentEffect === "Noise"
                    }
                }
            }
        }
    }
}
