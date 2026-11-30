import QtQuick 2.15
import QtQuick.Controls 2.15
import Qt5Compat.GraphicalEffects
import QtQuick.Layouts 1.15

import EngineOS.UI.Style 1.0
import EngineOS.UI.Controls 1.0

import Planck 1.0

import Common

Item {
    id: profilesLoginContent
    objectName: "profilesLoginContent"

    GridLayout {
        id: layout
        rowSpacing: 0
        anchors {
            fill: parent
            leftMargin: flow === GridLayout.TopToBottom ? 32 : 92
            rightMargin: flow === GridLayout.TopToBottom ? 32 : 92
            topMargin: 60
        }
        flow: planckQuickView.contentItemOrientation === ContentItemOrientation.Portrait
            ? GridLayout.TopToBottom
            : GridLayout.LeftToRight

        ColumnLayout {
            id: advertising
            Layout.alignment: layout.flow === GridLayout.TopToBottom ? Qt.AlignHCenter : 0
            spacing: 16

            Label {
                objectName: "ProfilesLoginContent_Label"
                Layout.preferredWidth: 592
                text: "Connect.\nDiscover.\nPlay."
                font: Style.fontAdvertising
                color: Style.font02Color
                lineHeight: 0.9
            }

            GridLayout {
                columns: 2
                rowSpacing: 8

                Label {
                    text: "\u2022"
                    font: Style.fontDisplayBold
                    color: Style.font02Color
                    Layout.preferredHeight: 28
                    verticalAlignment: Text.AlignVCenter
                }
                Label {
                    objectName: "ProfilesLoginContent_Line1"
                    text: (Math.scI18n ? Math.scI18n.t("Подключите профиль Engine DJ к устройству.") : "Подключите профиль Engine DJ к устройству.")
                    font: Style.fontH1
                    color: Style.font02Color
                }

                Label {
                    text: "\u2022"
                    font: Style.fontDisplayBold
                    color: Style.font02Color
                    Layout.preferredHeight: 28
                    verticalAlignment: Text.AlignVCenter
                }
                Label {
                    objectName: "ProfilesLoginContent_Line2"
                    text: "Узнавайте о предложениях и специальных акциях."
                    font: Style.fontH1
                    color: Style.font02Color
                }

                Label {
                    text: "\u2022"
                    font: Style.fontDisplayBold
                    color: Style.font02Color
                    Layout.preferredHeight: 28
                    verticalAlignment: Text.AlignVCenter
                }
                Label {
                    objectName: "ProfilesLoginContent_Line3"
                    text: "Используйте самую мощную встроенную"
                    font: Style.fontH1
                    color: Style.font02Color
                }

                Label {
                    text: ""
                    font: Style.fontDisplayBold
                    color: Style.font02Color
                    Layout.preferredHeight: 28
                    verticalAlignment: Text.AlignVCenter
                }
                Label {
                    objectName: "ProfilesLoginContent_Line4"
                    text: "DJ-платформу."
                    font: Style.fontH1
                    color: Style.font02Color
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            visible: layout.flow === GridLayout.TopToBottom
        }

        Rectangle {
            Layout.alignment: Qt.AlignCenter
            Layout.preferredHeight: layout.flow === GridLayout.TopToBottom ? 2 : advertising.height
            Layout.preferredWidth: 2
            Layout.fillWidth: layout.flow === GridLayout.TopToBottom
            color: Style.font01Color
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            visible: layout.flow === GridLayout.TopToBottom
        }

        ProfilesPairingQR {
            Layout.alignment: layout.flow === GridLayout.TopToBottom ? Qt.AlignHCenter : 0
            Layout.preferredHeight: layout.flow === GridLayout.TopToBottom ? 150 : advertising.height
            Layout.minimumWidth: 492
            onLoggedIn: controller.selectedView = ProfilesLoginController.ProfilesSuccess
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: layout.flow === GridLayout.TopToBottom
        }
    }
}
