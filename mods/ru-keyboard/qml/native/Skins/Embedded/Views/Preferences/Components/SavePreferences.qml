import QtQuick 2.0
import airQuick 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0
import "../../../Items"

Item {
    id: savePreferencesEntry
    width: parent.width
    height: preferences.entryHeight

    DriveName {
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: saveProfileButton.left
            topMargin: 85
        }
        height: 30
    }

    MouseArea {
        id: saveProfileButton
        z: 5
        anchors {
            topMargin: 62
            top: parent.top
            right: parent.right
        }

        width: 350
        height: 70

        onClicked: Planck.getProperty("/Client/Preferences/Profile/SaveApplicationProfile").translator.state = true
        visible: devicesConnected && isNotFolderDrive

        readonly property bool devicesConnected: Planck.librarianController.devicesController.deviceModelCountObserver
                .count > 0
        readonly property bool isNotFolderDrive: !Planck.librarianController.devicesController
            .isCurrentDeviceFolderDrive

        Rectangle {
            anchors.fill: parent
            color: parent.pressed ? Style.active01Color : Style.icon01Color
            radius: 5
            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }
        }

        Text {
            anchors {
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: 1
                right: parent.right
                rightMargin: 30
            }
            text: (Math.scI18n ? Math.scI18n.t("СОХРАНИТЬ НА НАКОПИТЕЛЬ") : "СОХРАНИТЬ НА НАКОПИТЕЛЬ")
            font: preferences.inlineButtonFont.font
            color: Style.fontInverted02Color
            verticalAlignment: Text.AlignBottom
        }

        Image {
            anchors {
                verticalCenter: parent.verticalCenter
                left: parent.left
                leftMargin: 22
            }
            height: 30
            width: 42
            source: Qt.resolvedUrl("img/icon_JP07_export.png")
        }
    }
}
