import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0
import "../Items"

ElementsSettings.Section {
    id: section

    required property MixerMenuMicrophonePage controller

    label: (Math.scI18n ? Math.scI18n.t("Основные") : "Основные")
    content: [
        SendMicTo {
            id: sendMicToZone
            controller: section.controller
        },
        ElementsSettings.Separator {
            visible: sendMicToZone.visible && micAntiFeedback.visible
        },
        MixerMenuMicAntiFeedback {
            id: micAntiFeedback
        }
    ]
}
