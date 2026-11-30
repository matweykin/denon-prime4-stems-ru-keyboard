import QtQuick 2.15

import EngineOS.UI.Style 1.0
import Planck 1.0
import "../../Items/Base"

Overlay {
    id: outputEQLayout
    objectName: "OutputEQOverlay"

    readonly property OutputEQViewControllerInterface view: PlanckGUI.views.getOutputEQ()

    shown: view && view.outputEQVisible
    onHideRequested: view.hide()
    onShowRequested: view.show()
    contentMargin: PlanckGUI.views.isPortrait ? 16 : 112
    bottomMargin: 30
    headerComponent: OverlayHeader {
        title: (Math.scI18n ? Math.scI18n.t("Эквалайзер выхода") : "Эквалайзер выхода")
        titleComponentAttachment: null
        onCrossClicked: view.hide()
    }
    contentComponent: OutputEQView {
        view: outputEQLayout.view
    }
}
