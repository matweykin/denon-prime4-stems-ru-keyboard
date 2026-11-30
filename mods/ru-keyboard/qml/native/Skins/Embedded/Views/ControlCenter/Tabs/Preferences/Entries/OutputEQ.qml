import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    property OutputEQViewControllerInterface view: PlanckGUI.views.getOutputEQ()
    active: view && !PlanckGUI.views.mixerMenu

    sourceComponent: PrefsButtonEntry {
        text: (Math.scI18n ? Math.scI18n.t("Эквалайзер выхода") : "Эквалайзер выхода")
        buttonText: root.scT("Open")
        onClicked: view.show()
    }
}
