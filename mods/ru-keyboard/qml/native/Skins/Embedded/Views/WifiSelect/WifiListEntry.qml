import QtQuick 2.0
import QtQuick.Layouts 1.15

import EngineOS.UI.Style 1.0
import EngineOS.UI.Controls 1.0

import Planck 1.0
import "../../Items"

FlatButton {
    id: entry
    objectName: "Wifi_ListEntry"
    width: !!parent ? parent.width : 0
    height: 72
    background: Rectangle {
        color: parent.pressed
            ? Style.surface02Color
            : parent.ListView.isCurrentItem
              ? Style.surface04Color
              : Style.surface02Color
        radius: 2
    }

    RowLayout {
        anchors {
            fill: parent
            margins: 8
            leftMargin: 20
            rightMargin: 30
        }
        spacing: 20

        Spinner {
            id: spinner
            width: iconOuter.height
            height: iconOuter.height
            running: true
            visible: connecting || Planck.librarianController.wifiController.isConnectingTo === name
        }

        ColoredImage {
            id: iconOuter
            objectName: "Wifi_ListEntryOuterIcon"
            visible: !spinner.visible
            source: connected && !online
                ? Qt.resolvedUrl("img/icon_wifi_no_connection.png")
                : Qt.resolvedUrl("img/icon_wifi_full_connection.png")
            color: connected && !online ? Style.icon02Color : Style.disabled01Color

            ColoredImage {
                id: iconInner
                objectName: "Wifi_ListEntryInnerIcon"
                anchors.fill: parent
                visible: !connected || online

                source: {
                    const value = strength || 0
                    if (value >= 75) {
                        Qt.resolvedUrl("img/icon_wifi_full_connection.png")
                    } else if (value >= 25) {
                        Qt.resolvedUrl("img/icon_wifi_medium_connection.png")
                    } else if (value >= 0) {
                        Qt.resolvedUrl("img/icon_wifi_low_connection.png")
                    }
                }

                color: online ? Style.active01Color : Style.icon02Color
            }
        }

        ColoredImage {
            objectName: "Wifi_ListEntryLockedIcon"
            opacity: securityType > 1 ? 1 : 0
            source: Qt.resolvedUrl("img/icon_locked.png")
            color: Style.icon02Color
        }

        Column {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true

            Text {
                objectName: "Wifi_ListEntryNetworkName"
                color: Style.font02Color
                font: Style.fontH1
                text: name
            }

            Text {
                font: Style.fontH4
                text: online ? (Math.scI18n ? Math.scI18n.t("Подключено") : "Подключено") : (Math.scI18n ? Math.scI18n.t("Нет подключения к интернету") : "Нет подключения к интернету")
                color: online ? Style.active01Color : Style.font01Color
                visible: connected || online
            }
        }

        FlatButton {
            objectName: "Wifi_ListEntryNetworkInfoButton"
            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
            Layout.preferredWidth: 56
            Layout.preferredHeight: 56
            icon.width: 56
            icon.height: 56
            background: null
            icon.source: Qt.resolvedUrl("../img/icon_more.png")
            onClicked: Planck.librarianController.wifiController.showInformationDialog(name)
        }
    }
}
