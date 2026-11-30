import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property TransitionFxViewInterface view: PlanckGUI.views.transitionFx
    active: Config.audio.fx.hasTransitionFx && !Config.device.hasHardwareFaderFxButtons && view

    sourceComponent: SwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Снять с охраны после запуска") : "Снять с охраны после запуска")
        checked: view.disarmAfterTrigger
        onClicked: view.disarmAfterTrigger = !view.disarmAfterTrigger
    }
}
