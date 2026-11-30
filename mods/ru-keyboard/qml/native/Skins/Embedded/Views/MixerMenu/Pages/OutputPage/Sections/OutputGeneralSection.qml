import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0
import "../Items"

ElementsSettings.Section {
    id: section

    required property MixerMenuOutputPage controller

    label: (Math.scI18n ? Math.scI18n.t("Основные") : "Основные")
    content: [
        MainVUMeter {
            id: mainVUMeter
            controller: section.controller
        },
        OutputGain {
            controller: section.controller
        }
    ]
}
