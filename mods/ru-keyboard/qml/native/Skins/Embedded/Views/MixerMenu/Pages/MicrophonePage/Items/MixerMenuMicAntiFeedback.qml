import QtQuick 2.12
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry
    objectName: "MixAntiFeedbackEntry"

    readonly property MicAntiFeedbackViewInterface controller: PlanckGUI.views.micAntiFeedback

    active: controller && !Config.device.hasHardwareMicAntiFeebackControl
    sourceComponent: ElementsSettings.SwitchEntry {
        label: (Math.scI18n ? Math.scI18n.t("Подавление обратной связи") : "Подавление обратной связи")
        checked: entry.controller.micAntiFeedbackEnabled
        onClicked: entry.controller.micAntiFeedbackEnabled = !entry.controller.micAntiFeedbackEnabled
    }
}
