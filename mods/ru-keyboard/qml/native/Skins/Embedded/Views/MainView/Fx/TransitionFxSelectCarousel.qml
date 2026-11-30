import QtQuick
import QtQuick.Layouts
import Planck
import UIKit.Elements.Settings as ElementsSettings
import UIKit.Style

Loader {
    active: Config.ui.hasTransitionFxSelectionPopup
    sourceComponent: DJFxSelectCarousel {
        id: control
        readonly property TransitionFxViewInterface view: PlanckGUI.views.transitionFx
        objectName: "Transition_Select_Carousel"
        title: (Math.scI18n ? Math.scI18n.t("Fader FX") : "Fader FX")
        visible: view.popup.visible
        hasCloseButton: view.popup.hasCloseButton
        model: view.popup.entries
        index: view.popup.index
        current: view.popup.current
        onAccepted: result => view.popup.select(result)
        onRejected: view.popup.abort()
        bottomContentItem: Item {
            // 'maximum' height as if all elements where visible
            //  to avoid the tiles to jump when switching between effects
            height: 230

            ColumnLayout {
                id: layout
                anchors {
                    left: parent.left
                    right: parent.right
                    margins: Math.max(16, (control.width - 780) / 2)
                    bottom: parent.bottom
                    bottomMargin: 32
                }
                spacing: 8

                Repeater {
                    id: rates
                    model: view.transitionFxEffectsWithRate.length

                    ElementsSettings.ListEntry {
                        objectName: "FaderFxParamEntry"
                        readonly property string effectName: view.transitionFxEffectsWithRate[index]
                        label: view.transitionFxRateParamName(effectName)
                        values: view.transitionFxAvailableRates(effectName)
                        currentValues: view.transitionFxRates[index]
                        onValueSelected: selectedValue => view.setTransitionFxRate(index, selectedValue)
                        visible: index === view.popup.index
                    }
                }
                ElementsSettings.Separator {
                    opacity: y
                } // a bit hacky but does the trick for now
                Repeater {
                    model: view.transitionFxEffectsWithSecondaryParam

                    ElementsSettings.SliderEntry {
                        objectName: "FaderFxParamEntry"
                        readonly property string effectName: view.transitionFxEffectsWithSecondaryParam[index]
                        label: view.transitionFxSecondaryParamName(effectName)
                        sliderValue: view.transitionFxSecondaryParamValues[index]
                        sliderValueText: view.transitionFxSecondaryParamText[index]
                        onSliderMoved: value => view.setTransitionFxSecondaryParam(index, value)
                        visible: !Config.device.hasHardwareFaderFxAmountKnob && index === view.popup.index
                    }
                }
                ElementsSettings.Separator {
                    visible: !Config.device.hasHardwareFaderFxAmountKnob
                }
                ElementsSettings.RadioSliderEntry {
                    objectName: "FaderFxTriggerEntry"
                    label: (Math.scI18n ? Math.scI18n.t("Запуск") : "Запуск")
                    activeColor: Style.active02Color
                    activeTextColor: Style.fontInverted02Color
                    valueWidth: 184
                    values: view.triggerSourceOptions
                    currentValue: view.triggerSourceOptions[view.triggerSource]
                    onValueSelected: selectedValue => view.setTriggerSource(selectedValue)
                }
                ElementsSettings.Separator {}
                ElementsSettings.SwitchEntry {
                    objectName: "FaderFxDisarmAfterTriggerEntry"
                    label: (Math.scI18n ? Math.scI18n.t("Снять с охраны после запуска") : "Снять с охраны после запуска")
                    checked: view.disarmAfterTrigger
                    onClicked: view.disarmAfterTrigger = !view.disarmAfterTrigger
                    backgroundColor: "transparent"
                }
            }
        }
    }
}
