import QtQuick 2.12
import UIKit.Elements.Settings 1.0 as ElementsSettings
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry
    objectName: "SendToEntry"

    required property MixerMenuMicrophonePage controller

    active: controller
    sourceComponent: ElementsSettings.ListEntry {
        label: (Math.scI18n ? Math.scI18n.t("Отправить на") : "Отправить на")
        values: entry.controller.micToValues
        currentValues: entry.controller.micToSelectedValues
        onValueSelected: selectedValue => entry.controller.micToValueSelected(values[selectedValue])
    }
}
