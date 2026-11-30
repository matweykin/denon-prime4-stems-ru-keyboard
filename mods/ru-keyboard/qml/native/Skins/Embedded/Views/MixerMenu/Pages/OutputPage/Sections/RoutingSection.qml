import QtQml 2.15
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0
import "../Items"

ElementsSettings.ConditionalEntry {
    id: section
    objectName: "Routing"

    required property MixerMenuOutputPage controller

    active: controller
    sourceComponent: ElementsSettings.Section {
        label: (Math.scI18n ? Math.scI18n.t("Маршрутизация") : "Маршрутизация")
        content: [
            SendToZoneOut {
                id: sendToZoneOut
                controller: section.controller
            }
        ]
    }
}
