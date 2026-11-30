import QtQuick 2.12
import Planck 1.0

import Embedded

ConditionalEntry {
    property OutputEQViewControllerInterface view: PlanckGUI.views.getOutputEQ()
    active: view

    sourceComponent: ButtonEntry {
        objectName: "OutputEqualizerButtonEntry"
        text: (Math.scI18n ? Math.scI18n.t("Эквалайзер выхода") : "Эквалайзер выхода")
        buttonText: root.scT("Open")
        onClicked: view.show()
    }
}
