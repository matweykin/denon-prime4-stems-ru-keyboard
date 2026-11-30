import QtQuick 2.12
import Planck 1.0
import "Base"

CCConditionalEntry {
    readonly property ExternalSoftwareFxViewInterface view: PlanckGUI.views.externalSoftwareFx
    active: view && view.fxVisible

    sourceComponent: CCButtonEntry {
        text: (Math.scI18n ? Math.scI18n.t("Программные FX") : "Программные FX")
        icon.source: Qt.resolvedUrl("img/icon_softwareFX.png")
        checked: view.fxEnabled
        spacing: 5
        topPadding: 5
        onClicked: view.setFxEnabled(!view.fxEnabled)
    }
}
