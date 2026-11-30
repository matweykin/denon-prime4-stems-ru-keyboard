import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import Qt5Compat.GraphicalEffects

import EngineOS.UI.Style 1.0
import "../../Items"

Item {
    id: profileInfo
    objectName: "profilesSuccessfulContent"

    property var controller: Planck.librarianController.profilesLoginController
    property bool deviceRegistered: controller.deviceRegistered
    property bool imageLoading: false
    property bool showProfileInfo: controller.showProfile && !imageLoading
    readonly property url defaultAvatarSource: Qt.resolvedUrl("img/default_avatar.png")

    Spinner {
        y: 180
        anchors.horizontalCenter: parent.horizontalCenter
        width: 100
        height: 100
        running: !showProfileInfo
        visible: !showProfileInfo
    }

    ColumnLayout {
        y: 12
        anchors.horizontalCenter: parent.horizontalCenter
        visible: showProfileInfo

        Label {
            id: name
            objectName: "ProfileInfoName"
            text: ""
            font: Style.fontDisplay
            color: Style.font02Color
            Layout.bottomMargin: 6
            Layout.preferredWidth: 800
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }

        Label {
            objectName: "ProfileInfoMessage"
            text: deviceRegistered ? (Math.scI18n ? Math.scI18n.t("Вход выполнен, устройство зарегистрировано") : "Вход выполнен, устройство зарегистрировано") : (Math.scI18n ? Math.scI18n.t("Вход выполнен") : "Вход выполнен")
            font: Style.fontH1
            color: Style.font02Color
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 18
        }

        Rectangle {
            width: 256
            height: width
            radius: width / 2
            color: Style.surface02Color
            border.color: Style.active01Color
            border.width: 4
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 20

            Image {
                id: image
                objectName: "ProfileImage"
                width: parent.width - 16
                height: width
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: mask
                }
                onStatusChanged: {
                    profileInfo.imageLoading = image.status === Image.Loading
                    if (image.status === Image.Error) {
                        if (source !== profileInfo.defaultAvatarSource) {
                            source = profileInfo.defaultAvatarSource
                        }
                    }
                }
                Rectangle {
                    id: mask
                    anchors.fill: parent
                    radius: height / 2
                    visible: false
                }
            }
        }

        Rectangle {
            color: Style.font02Color
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 2
            Layout.preferredWidth: 32
            Layout.bottomMargin: 20
            visible: deviceRegistered
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: deviceRegistered
            Label {
                text: (Math.scI18n ? Math.scI18n.t("Перейти") : "Перейти")
                font: Style.fontH1
                color: Style.font02Color
            }
            Label {
                text: "profile.inmusicbrands.com"
                font: Style.fontH1Medium
                color: Style.font02Color
            }
        }

        Label {
            text: "to view exclusive offers"
            font: Style.fontH1
            color: Style.font02Color
            Layout.alignment: Qt.AlignHCenter
            visible: deviceRegistered
        }
    }

    Connections {
        target: Planck.librarianController.profilesLoginController

        function onProfileNameRetrievedFromServer(profileName) {
            name.text = "Welcome, " + profileName
        }

        function onProfileImageSourceRetrievedFromServer(profileImageSource) {
            image.source = profileImageSource === "" ? profileInfo.defaultAvatarSource : profileImageSource
        }
    }
}
