import QtQuick 2.12
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry
    objectName: "SendToSpeakersButton"

    required property MixerMenuMicrophonePage controller

    active: controller.speakersAvailable
    sourceComponent: ElementsSettings.SwitchEntry {
        label: (Math.scI18n ? Math.scI18n.t("На колонки") : "На колонки")
        checked: entry.controller.micToSpeakers
        onClicked: entry.controller.toggleMicToSpeakers()
    }
}
