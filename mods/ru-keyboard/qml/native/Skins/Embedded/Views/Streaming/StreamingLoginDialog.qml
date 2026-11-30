import QtQuick 2.0
import airQuick 1.0
import Planck 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0
import "../../Items"
import "../../Items/Base"
import "../../Items/EmbeddedTextInput"

OverlayWithHeader {
    id: loginDialog
    objectName: "Streaming_Login_Dialog"

    readonly property bool accountSelected: Planck.librarianController.streamingInterfaceController.accountSelected

    readonly property QObjProperty pShowLoginPanel: Planck.getProperty("/Client/Librarian/Streaming/ShowLoginPanel")
    readonly property bool showLoginPanel: pShowLoginPanel &&
        pShowLoginPanel.translator &&
        pShowLoginPanel.translator.state

    readonly property StreamingInterfaceController controller: Planck.librarianController.streamingInterfaceController
    property StreamingProviderInterface provider: null

    anchors.fill: parent
    decorator: ""
    pShow: loginDialog.pShowLoginPanel

    onAccountSelectedChanged: {
        if (accountSelected && showLoginPanel) {
            pShowLoginPanel.translator.state = false
        }
    }

	onCrossClicked: {
		if(provider && !provider.loggedIn && controller.selectedProvider === provider) {
			controller.cancelPairing()
		}
		controller.restorePreviouslySelectedSource()
	}

    Connections {
        target: loginDialog.controller
        function onShowLoginDialog(provider) {
			if (root.scQuiet() || root.scUnasked(provider)) return
            pShow.translator.state = true
            loginDialog.provider = provider
        }
        function onHideLoginDialog() {
            pShow.translator.state = false
        }
    }

    contentComponent: Item {
        Connections {
            target: loginDialog
            function onShowLoginPanelChanged() {
                if (!showLoginPanel) {
                    usernameField.text = ""
                    passwordField.text = ""
                    forceActiveFocus()
                } else {
                    usernameField.forceActiveFocus()
                }
            }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            onPressed: mouse => {
                mouse.accepted = false
                forceActiveFocus()
            }
        }

        Connections {
            target: loginDialog.provider
            function onLoginSucceeded() {
                spinner.running = false
            }
            function onLoginFailed() {
                spinner.running = false
            }
        }

        FocusScope {
            anchors.horizontalCenter: parent.horizontalCenter
            y: activeFocus || !usernameField.empty || !passwordField.empty ? -154 : 0
            Behavior on y {
                NumberAnimation {
                    duration: 150
                }
            }
            width: layout.width
            height: layout.height

            Column {
                id: layout
                spacing: 20

                ColoredImage {
                    objectName: "Streaming_Login_Logo"
                    // Do not set the width and height explicitly here.
                    // Instead request the proper Logo.png from the designer
                    // which as of now as a height of 132px.
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: source != "" // != is intended as it is comparing a string against an url
                    source: loginDialog.provider ? `qrc:/streaming/${loginDialog.provider.providerType}/Logo.png` : ""
                    color: Style.icon01Color
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    horizontalAlignment: Text.AlignHCenter
					text: root.scBrand(`Войдите в ${loginDialog.provider ? loginDialog.provider.displayName: ""}, чтобы открыть свои треки и плейлисты.`)
                    font: hintFont.font
                    color: Style.font02Color

                    AIRFont {
                        id: hintFont
                        family: root.robotoLightFontLoader.name
                        pointSizeF: 20
                    }
                }

                Flow {
                    flow: PlanckGUI.views.isPortrait ? Flow.TopToBottom : Flow.LeftToRight
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        horizontalCenterOffset: 0
                    }
                    spacing: 20

                    StreamingInputField {
                        objectName: "StreamingUsernameField"
                        id: usernameField
                        width: 500
                        height: 80
                        padding: 8
                        placeholderText: "Username"
                        focus: true
                        KeyNavigation.tab: passwordField
                        KeyNavigation.backtab: loginButton.enabled ? loginButton : null
                    }

                    PasswordTextInput {
                        objectName: "StreamingPasswordField"
                        id: passwordField
                        width: 500
                        height: 80
                        padding: 8
                        inputMethodHints: Qt.ImhPreferLowercase
                        backgroundColor: inputHasFocus ? Style.surface04Color : Style.surface03Color
                        Behavior on backgroundColor {
                            ColorAnimation {
                                duration: 205
                            }
                        }
                        textColor: Style.font01Color
                        placeholderColor: Style.font01Color
                        selectionColor: Style.icon01Color
                        selectedTextColor: Style.fontInverted02Color
                        cursorColor: Style.active01Color
                        KeyNavigation.tab: loginButton.enabled ? loginButton : null
                        KeyNavigation.backtab: usernameField
                    }
                }

                Row {
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        horizontalCenterOffset: spinner.visible ? spinner.width / 2 : 0
                    }

                    AIRButton {
                        id: loginButton
                        objectName: "LoginButton"
                        width: 500
                        height: 80
                        enabled: !usernameField.empty && !passwordField.empty && !spinner.running
                        onClicked: login()
                        Keys.onEnterPressed: login()
                        Keys.onReturnPressed: login()
                        KeyNavigation.backtab: passwordField

                        function login() {
                            spinner.running = true

                            // unlikely it is not possible to register an enum without Qt's macromania.
                            const origin = 1 // Streaming::EventOrigin::User

                            loginDialog.provider.loginToService(
                                JSON.stringify({
                                    provider: loginDialog.provider.name,
                                    username: usernameField.text,
                                    password: passwordField.text,
                                }),
                                origin,
                                "userInterfaceLogin"
                            )
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: {
                                if (parent.enabled) {
                                    parent.pressed ? Style.active02Color : Style.active01Color
                                } else {
                                    Style.fontInverted02Color
                                }
                            }
                            Behavior on color {
                                ColorAnimation {
                                    duration: 205
                                }
                            }
                            radius: height / 2
                        }

                        Text {
                            anchors.centerIn: parent
                            text: (Math.scI18n ? Math.scI18n.t("ВОЙТИ") : "ВОЙТИ")
                            color: {
                                if (parent.enabled) {
                                    parent.pressed ? Style.font02Color : Style.fontInverted02Color
                                } else {
                                    Style.disabled01Color
                                }
                            }
                            Behavior on color {
                                ColorAnimation {
                                    duration: 205
                                }
                            }
                            font: loginFont.font

                            AIRFont {
                                id: loginFont
                                family: root.robotoMediumFontLoader.name
                                pointSizeF: 20
                            }
                        }
                    }

                    Spinner {
                        id: spinner
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 40
                        visible: opacity > 0
                        opacity: running ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: 150
                            }
                        }
                    }
                }
            }
        }
    }
}
