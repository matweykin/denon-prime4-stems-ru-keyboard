import QtQuick 2.12
import UIKit.Elements.Settings 1.0 as ElementsSettings
import UIKit.Elements 1.0 as Elements
import Planck 1.0

ElementsSettings.ConditionalEntry {
    id: entry
    objectName: "SendToEntry"

    required property MixerMenuOutputPage controller

    active: controller
    sourceComponent: ElementsSettings.ListEntry {
        label: (Math.scI18n ? Math.scI18n.t("На выход Zone") : "На выход Zone")
        values: entry.controller.zoneOutAssignChannels
        currentValues: entry.controller.zoneOutAssignSelectedChannel
        onValueSelected: selectedValue => entry.controller.zoneOutAssignChannelSelected(selectedValue)
        style: PlanckGUI.views.isPortrait
            ? ElementsSettings.ListEntryStyles.Style.SpinBox
            : ElementsSettings.ListEntryStyles.Style.Row
    }
}
