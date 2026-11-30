import QtQuick
import Planck
import "Base"

CCButtonEntry {
    id: buttonEntry
    text: (Math.scI18n ? Math.scI18n.t("Редактирование Beat Grid") : "Редактирование Beat Grid")
    icon.source: Qt.resolvedUrl("img/icon_beatgridedit.png")
    onClicked: PlanckGUI.views.beatGridEditor(planckQuickView.screenLocation).onControlCentreButtonClicked()
}
