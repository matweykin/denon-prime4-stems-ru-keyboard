import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

import EngineOS.UI.Style 1.0

import Planck 1.0
import "../../Items"

ColumnLayout {
    spacing: 0
    property var controller: Planck.librarianController.profilesLoginController

    ColoredImage {
        source: Qt.resolvedUrl("img/icon_wifi_no_connection.png")
        color: Style.disabled01Color
        Layout.preferredHeight: 80
        Layout.preferredWidth: 80
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 54
        Layout.bottomMargin: 42
    }

    Label {
        Layout.alignment: Qt.AlignHCenter
        text: "Please connect to the internet\nto register your device."
        font: Style.fontH1
        color: Style.font01Color
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        Layout.bottomMargin: 52
    }

    RoundButton {
        id: selectWifiButton
        Layout.alignment: Qt.AlignHCenter
        text: (Math.scI18n ? Math.scI18n.t("Выберите сеть Wi‑Fi") : "Выберите сеть Wi‑Fi")
        font: Style.fontH2
        implicitWidth: 230
        implicitHeight: 64
        contentItem: Label {
            text: selectWifiButton.text
            font: selectWifiButton.font
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            color: selectWifiButton.down ? Style.font02Color : Style.surface01Color
        }
        background: Rectangle {
            color: selectWifiButton.down ? Style.surface03Color : Style.active01Color
            radius: selectWifiButton.radius
        }
        onClicked: {
            controller.selectedView = ProfilesLoginController.WifiSelect
        }
    }
}
