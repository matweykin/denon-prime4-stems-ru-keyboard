import QtQuick 2.0
import Planck 1.0

Entry {
    text: (Math.scI18n ? Math.scI18n.t("Обновить прошивку") : "Обновить прошивку")

    EntryButton {
        width: 150
        anchors {
            right: parent.right
            rightMargin: 40
            verticalCenter: parent.verticalCenter
        }
        text: (Math.scI18n ? Math.scI18n.t("Перезагрузить") : "Перезагрузить")
        onClicked: PlanckGUI.updater.checkAsyncAndStart()
    }
}
