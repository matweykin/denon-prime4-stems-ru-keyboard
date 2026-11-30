import QtQuick 2.12
import Planck 1.0
import "Base"

CCConditionalEntry {
    active: Config.device.hasComputerMode

    sourceComponent: CCButtonEntry {
        text: (Math.scI18n ? Math.scI18n.t("Режим Computer") : "Режим Computer")
        icon.source: "qrc:/Skins/UIKit/Icons/MassStorageModeLarge.png"
        onClicked: PlanckGUI.views.storageMode.buttonPressed()
    }
}
