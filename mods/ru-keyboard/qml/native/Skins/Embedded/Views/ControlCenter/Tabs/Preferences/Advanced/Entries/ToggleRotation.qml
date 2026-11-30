import QtQuick 2.12
import EngineOS.UI.Style 1.0
import "../../Entries/Base"

PrefsButtonEntry {
    text: "Переключить ориентацию"
    buttonText: (Math.scI18n ? Math.scI18n.t("Переключить") : "Переключить")
    onClicked: {
        PlanckGUI.toggleRotation()
        Planck.reboot()
    }
}
