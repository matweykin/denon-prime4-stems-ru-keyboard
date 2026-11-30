import QtQuick
import QtQuick.Layouts

import EngineOS.UI.Controls
import EngineOS.UI.Style
import Planck
import UIKit.Icons
import "../../Items" as Embedded

Item {
    id: sourceScreenHeader
    implicitHeight: 72
    implicitWidth: 300

    readonly property SourceScreenViewControllerInterface controller: PlanckGUI.views.sourceScreenView

    // mouse event blocker
    MouseArea {
        anchors.fill: parent
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: controller.expanded ? 32 : 16
        anchors.rightMargin: 8

        spacing: 0

        Text {
            color: Style.font02Color
            font: Style.fontH0
            text: (Math.scI18n ? Math.scI18n.t("Источник") : "Источник")
        }

        Item {
            Layout.fillWidth: true
        }

        Button {
            Layout.fillHeight: true
            Layout.preferredWidth: height

            readonly property bool isWifiEnabled: Planck.librarianController.wifiController.isWifiEnabled
            icon.source: isWifiEnabled
                ? "qrc:/Skins/UIKit/Icons/WifiFullSignal.png"
                : "qrc:/Skins/UIKit/Icons/WifiNoSignal.png"

            onClicked: {
                if (!isWifiEnabled) {
                    Planck.librarianController.wifiController.enableWifi()
                }
                Planck.getProperty("/GUI/ShowWifiView").translator.state = true
            }
            visible: Config.device.hasWifi && controller.expanded
        }

        Button {
            objectName: "SourceScreenHeaderExpandButton"
            Layout.fillHeight: true
            Layout.preferredWidth: height
            icon.source: "qrc:/Skins/UIKit/Icons/Expand.png"
            onClicked: controller.onExpandButtonClicked()
            visible: !controller.expanded
        }

        Embedded.DialogCloseButton {
            objectName: "SourceScreenHeaderCloseButton"
            Layout.fillHeight: true
            Layout.preferredWidth: height
            onClicked: controller.close()
            visible: controller.expanded
        }
    }
}
