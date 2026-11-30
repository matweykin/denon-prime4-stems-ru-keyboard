import QtQuick 2.12
import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0
import StateMap 1.0
import "Base"

PrefsEntry {
    id: timeZoneEntry
    text: (Math.scI18n ? Math.scI18n.t("Часовой пояс") : "Часовой пояс")

    Row {
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
            rightMargin: 40
        }

        spacing: 30

        Text {
            id: currentTimeZone
            objectName: "currentTimeZone"
            width: 350
            horizontalAlignment: Text.AlignRight
            anchors.verticalCenter: parent.verticalCenter
            color: Style.font01Color
            font: Style.fontH2

            function update() {
                text = Planck.timeDateController.getSystemTimeZone()
                visible = !Planck.timeDateController.isSystemTimeZoneUTC()
            }

            Component.onCompleted: update()
        }

        Connections {
            target: Planck.timeDateController
            function onSystemTimeZoneSetSucceeded() {
                timeZoneUpdateTimer.restart()
            }
        }

        Timer {
            id: timeZoneUpdateTimer
            interval: 1000
            running: false
            repeat: false
            triggeredOnStart: false
            onTriggered: currentTimeZone.update()
        }
    }
}
