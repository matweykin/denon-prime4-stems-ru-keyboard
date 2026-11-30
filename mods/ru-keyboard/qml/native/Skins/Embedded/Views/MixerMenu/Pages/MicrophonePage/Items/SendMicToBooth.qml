import QtQuick 2.12
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry
    objectName: "SendToBoothButton"

    required property MixerMenuMicrophonePage controller

    active: controller.boothAvailable
    sourceComponent: ElementsSettings.SwitchEntry {
        label: (Math.scI18n ? Math.scI18n.t("На Booth") : "На Booth")
        checked: entry.controller.micToBooth
        onClicked: entry.controller.toggleMicToBooth()
    }
}
