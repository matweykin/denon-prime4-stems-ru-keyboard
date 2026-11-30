import QtQuick 2.12
import QtQuick.Layouts 1.12
import QtQml.Models 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    id: micFx
    objectName: "MicEffects"
    readonly property MicFxViewInterface view: PlanckGUI.views.micFx
    active: !Config.ui.hasMixerMenu && view
    sourceComponent: Section {
        label: (Math.scI18n ? Math.scI18n.t("Эффекты микрофона") : "Эффекты микрофона")
        MicFxEnable {
            view: micFx.view
        }
        MicFxAmount {
            view: micFx.view
        }
        MicFxSelectEffect {
            view: micFx.view
        }
        Repeater {
            id: secondaryParamRepeater
            model: micFx.view ? micFx.view.micFxEffectsWithSecondaryParam : 0
            MicFxSecondaryParam {
                view: micFx.view
                indexOfEffectWithSecondaryParam: index
                effectName: micFx.view.micFxEffectsWithSecondaryParam[index]
                secondaryParamName: micFx.view.micFxSecondaryParamName(effectName)
            }
        }
        Repeater {
            id: speedRepeater
            model: micFx.view ? micFx.view.micFxEffectsWithSpeed.length : 0
            MicFxSpeed {
                view: micFx.view
                effectsWithSpeedIndex: index
                effectName: micFx.view.micFxEffectsWithSpeed[index]
            }
        }
    }
}
