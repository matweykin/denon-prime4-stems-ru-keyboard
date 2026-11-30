import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    property MicAntiFeedbackViewInterface view
    active: view

    sourceComponent: SwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Подавитель обратной связи") : "Подавитель обратной связи")
        checked: view.micAntiFeedbackEnabled
        onClicked: view.micAntiFeedbackEnabled = !view.micAntiFeedbackEnabled
    }
}
