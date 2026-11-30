import QtQuick 2.12
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0

ElementsSettings.SwitchEntry {
    objectName: "SendToHeadphonesButton"

    required property MixerMenuMicrophonePage controller

    label: (Math.scI18n ? Math.scI18n.t("На наушники") : "На наушники")
    checked: controller.micToHeadphones
    onClicked: controller.toggleMicToHeadphones()
}
