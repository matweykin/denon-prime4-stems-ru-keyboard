import QtQuick 2.12
import Planck 1.0
import "Base"

CCConditionalEntry {
    readonly property MixerMenuInterface controller: PlanckGUI.views.mixerMenu
    active: !!controller && !Config.device.hasHardwareMixerMenuButton

    sourceComponent: CCButtonEntry {
        text: (Math.scI18n ? Math.scI18n.t("Меню микшера") : "Меню микшера")
        icon.source: Qt.resolvedUrl("img/icon_mixermenu.png")
        onClicked: controller.show()

        BetaBanner {}
    }
}
