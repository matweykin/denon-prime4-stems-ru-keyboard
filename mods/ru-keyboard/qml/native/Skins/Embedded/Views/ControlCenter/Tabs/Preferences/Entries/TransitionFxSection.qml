import QtQuick 2.12
import QtQuick.Layouts 1.12
import QtQml.Models 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    id: transitionFx
    readonly property TransitionFxViewInterface view: PlanckGUI.views.transitionFx
    active: view && !Config.ui.hasTransitionFxSelectionPopup
    sourceComponent: Section {
        label: (Math.scI18n ? Math.scI18n.t("Эффекты фейдера") : "Эффекты фейдера")
        TransitionFxSelectEffect {
            view: transitionFx.view
        }
        ListEntry {
            text: (Math.scI18n ? Math.scI18n.t("Источник запуска") : "Источник запуска")
            visible: typeof root !== "undefined" && root && root.scHasMixer
            readonly property var vfx: transitionFx.view
            values: ["Off", "All Faders", "Upfader Only"]
            currentValue: vfx ? (!vfx.enabled ? "Off" : (vfx.triggerSource === 1 ? "Upfader Only" : "All Faders")) : (root.scUpfaderEcho ? "Upfader Only" : "Off")
            onSelected: function(index) {
                const on = index !== 0
                root.scUpfaderEcho = on
                root.scSetTransitionFx(vfx, on, index === 2)
                root.scCall("upfaderEcho=" + (on ? "1" : "0"))
            }
        }
        Repeater {
            id: rateRepeater
            model: transitionFx.view ? transitionFx.view.transitionFxEffectsWithRate.length : 0
            TransitionFxRate {
                view: transitionFx.view
                effectsWithRateIndex: index
                effectName: transitionFx.view.transitionFxEffectsWithRate[index]
                rateParamName: transitionFx.view.transitionFxRateParamName(effectName)
            }
        }
        Repeater {
            id: secondaryParamRepeater
            model: transitionFx.view ? transitionFx.view.transitionFxEffectsWithSecondaryParam : 0
            TransitionFxSecondaryParam {
                view: transitionFx.view
                indexOfEffectWithSecondaryParam: index
                effectName: transitionFx.view.transitionFxEffectsWithSecondaryParam[index]
                secondaryParamName: transitionFx.view.transitionFxSecondaryParamName(effectName)
            }
        }

        TransitionFxDisarm {}
    }
}
