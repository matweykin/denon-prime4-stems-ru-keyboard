import QtQuick 2.12
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry

    required property MixerMenuMicrophonePage controller

    active: controller.zoneAvailable
    sourceComponent: ElementsSettings.SwitchEntry {
        label: (Math.scI18n ? Math.scI18n.t("На Zone") : "На Zone")
        checked: entry.controller.micToZone
        onClicked: entry.controller.toggleMicToZone()
    }
}
