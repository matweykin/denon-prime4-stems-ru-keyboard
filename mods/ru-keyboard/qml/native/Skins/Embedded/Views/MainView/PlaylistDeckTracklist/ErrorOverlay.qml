import QtQuick 2.12
import QtQml 2.7
import Planck 1.0
import EngineOS.UI.Style 1.0

Rectangle {
    id: overlay
    required property bool hasError
    property alias message: text.text

    anchors.fill: parent
    z: 10
    color: Style.opaqueBase01Color
    opacity: hasError ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: 200
        }
    }

    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        Text {
            id: text
            width: parent.width
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            color: Style.font02Color
            font: Style.fontH2
        }

        Rectangle {
            anchors.margins: 10
            anchors {
                margins: 10
                horizontalCenter: parent.horizontalCenter
                top: text.bottom
            }
            border {
                width: 1
                color: Style.surface01Color
            }
            width: 150
            height: 60
            radius: 5
            color: Style.surface02Color

            Text {
                anchors.centerIn: parent
                text: (Math.scI18n ? Math.scI18n.t("Повторить") : "Повторить")
                color: Style.font02Color
                font: Style.fontH2
            }

            MouseArea {
                anchors.fill: parent
                enabled: playlistDeckTracklist.hasSubscriptionLevelTooLowError
                onPressed: {
                    Planck.librarianController.playlistDeckController.retryStreamingDownload()
                }
            }
        }
    }
}
