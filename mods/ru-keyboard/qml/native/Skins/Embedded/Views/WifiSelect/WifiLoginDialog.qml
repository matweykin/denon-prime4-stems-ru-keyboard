import QtQuick 2.0

import EngineOS.UI.Style 1.0
import EngineOS.UI.Controls 1.0

import airQuick 1.0
import Planck 1.0
import "../../Items"
import "../../Items/Base"
import "../../Items/EmbeddedTextInput"

DialogBase {
    id: wifiLoginDialog

    Rectangle {
        anchors.fill: parent
        color: Style.surface01Color
    }

    AIRMouseEventBlocker {}

    FocusScope {
        id: box
        anchors.horizontalCenter: parent.horizontalCenter
        y: 60
        width: layout.width + 40
        height: layout.height + 40

        Column {
            id: layout
            anchors.centerIn: parent
            spacing: 40

            Repeater {
                id: repeater
                model: Planck.librarianController.wifiController.getSelectedModel()
                delegate: Row {
                    anchors.left: parent.left

                    readonly property bool isConnected: connected || false
                    onIsConnectedChanged: {
                        if (isConnected) {
                            spinner.running = false
                            wifiLoginDialog.close()
                        }
                    }

                    Text {
                        id: nameItem
                        anchors.verticalCenter: parent.verticalCenter
                        text: (Math.scI18n ? Math.scI18n.t("Введите пароль для сети «") : "Введите пароль для сети «") + name + "»"
                        color: Style.font02Color
                        font: Style.fontTitle
                    }
                }
            }

            PasswordTextInput {
                id: passwordField
                anchors.horizontalCenter: parent.horizontalCenter
                width: wifiLoginDialog.width < 1000 ? 500 : 800
                height: 72
                padding: 8
                focus: true
                placeholderText: ""
                text: Planck.commandLineArgumentValue("wifiPassword")
                enabled: !spinner.running
                opacity: enabled ? 1 : 0.75
                Behavior on opacity {
                    NumberAnimation {
                        duration: 150
                    }
                }
                onAccepted: connectButton.connectToWifi()
                Component.onCompleted: forceActiveFocus()
            }

            Row {
                id: buttons
                anchors.right: passwordField.right
                anchors.rightMargin: spinner.visible ? -(spinner.width + spacing) : 0
                spacing: 20

                FlatButton {
                    width: 200
                    height: 64
                    text: (Math.scI18n ? Math.scI18n.t("Отмена") : "Отмена")
                    font: Style.fontH1
                    background: Rectangle {
                        color: Style.surface02Color
                        radius: 4
                    }
                    onClicked: {
                        if (spinner.running) {
                            spinner.running = false
                            Planck.librarianController.wifiController.disconnect()
                        } else {
                            Planck.librarianController.wifiController.onPasswordCancelled()
                            wifiLoginDialog.close()
                        }
                    }
                }

                FlatButton {
                    id: connectButton
                    width: 200
                    height: 64
                    text: (Math.scI18n ? Math.scI18n.t("Подключиться") : "Подключиться")
                    font: Style.fontH1

                    readonly property bool passwordOk: passwordField.text.length >= 8

                    enabled: passwordOk && !spinner.visible
                    upColor: connectButton.enabled && connectButton.passwordOk
                        ? Style.surface01Color
                        : Style.disabled01Color
                    background: Rectangle {
                        color: connectButton.enabled && connectButton.passwordOk
                            ? Style.active01Color
                            : Style.surface02Color
                        radius: 4
                    }

                    onClicked: {
                        connectToWifi()
                    }

                    Connections {
                        target: Planck.librarianController.wifiController
                        function onRetriggerPasswordEntry() {
                            Planck.librarianController.wifiController.onPasswordReceived(passwordField.text)
                        }
                    }

                    function connectToWifi() {
                        if (!spinner.running) {
                            spinner.running = true

                            if (Planck.librarianController.wifiController.hasPendingInputRequest()) {
                                Planck.librarianController.wifiController.onPasswordReceived(passwordField.text)
                            } else {
                                Planck.librarianController.wifiController.connectSelectedWifi()
                            }
                        }
                    }
                }

                Spinner {
                    id: spinner
                    anchors.verticalCenter: parent.verticalCenter
                    width: 60
                    height: 60
                    visible: opacity > 0
                    opacity: running ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 150
                        }
                    }
                }

                Connections {
                    target: Planck.librarianController.wifiController
                    function onLoginFailed() {
                        spinner.running = false
                    }
                    function onLoginSucceeded() {
                        wifiLoginDialog.close()
                    }
                }
            }
        }
    }

    Component.onDestruction: {
        Planck.librarianController.wifiController.passwordDialogVisible = false
    }
}
