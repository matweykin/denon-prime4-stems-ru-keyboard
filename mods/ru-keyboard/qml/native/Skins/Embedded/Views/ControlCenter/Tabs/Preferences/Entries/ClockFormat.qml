import QtQuick 2.12
import Planck 1.0
import "Base"

ButtonSwitchEntry {
    text: (Math.scI18n ? Math.scI18n.t("24-часовой формат") : "24-часовой формат")
    property TimeDateController controller: Planck.timeDateController
    checked: controller.is24Hours
    onClicked: controller.toggleTimeFormat()
}
