import QtQuick 2.0
import airQuick 1.0
import Planck 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0
import "../../Items"
import "../../Items/Base"
import "../../Items/Utils"

Loader {
    id: service

    readonly property QObjProperty pShowAcceptDenyPanel: Planck.getProperty(
        "/Client/Librarian/Streaming/ShowAcceptDenyPanel"
    )
    readonly property bool showLoginPanel: pShowAcceptDenyPanel &&
        pShowAcceptDenyPanel.translator &&
        pShowAcceptDenyPanel.translator.state

    readonly property StreamingInterfaceController controller: Planck.librarianController.streamingInterfaceController
    property StreamingProviderInterface provider: null

    anchors.fill: parent
    visible: showLoginPanel

    onVisibleChanged: {
        if (!visible && service.provider && !service.provider.loggedIn) {
            controller.cancelPairing()
            controller.restorePreviouslySelectedSource()
        }
    }

    sourceComponent: OverlayWithHeader {
        id: acceptDeny
        anchors.fill: parent
        decorator: ""
        pShow: service.pShowAcceptDenyPanel
        closeButtonVisible: false

        Connections {
            target: service.controller
            function onShowAcceptDenyDialog(provider) {
				if (root.scQuiet() || root.scUnasked(provider)) return
                service.provider = provider
                pShow.translator.state = true
            }
            function onLoginSuccessful(provider) {
                pShow.translator.state = false
            }
            function onHideLoginDialog() {
                pShow.translator.state = false
            }
        }

        contentComponent: Item {
            MouseArea {
                anchors.fill: parent
                onPressed: mouse => {
                    mouse.accepted = false
                    forceActiveFocus()
                }
            }

            Connections {
                target: service.controller
                function onPairingError(errorMessage) {
                    pShow.translator.state = false
                }
            }

            FocusScope {
                objectName: "StreamingAcceptDenyDialog"
                anchors.horizontalCenter: parent.horizontalCenter
                width: layout.width
                height: layout.height

                Column {
                    id: layout
                    spacing: 40

                    ColoredImage {
                        objectName: "StreamingAcceptDenyDialog_Logo"
                        anchors.horizontalCenter: parent.horizontalCenter
						width: root.scScope && root.scScope !== "tidal" ? 120 : 400
						height: root.scScope && root.scScope !== "tidal" ? 120 : (src.height / src.width) * width
						useOriginal: !!(root.scScope && root.scScope !== "tidal")
						color: Style.icon01Color
						source: service.provider ? (root.scScope && root.scScope !== "tidal" ? root.scIcon(root.scScope) : `qrc:/streaming/${service.provider.providerType}/Logo.png`) : ""
                    }

                    Text {
                        id: messageOne
                        objectName: "StreamingAcceptDenyDialog_MessageOne"
                        anchors.horizontalCenter: parent.horizontalCenter
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        horizontalAlignment: Text.AlignHCenter
						text: service.provider ? root.scT((Math.scI18n ? Math.scI18n.t("Подключение к") : "Подключение к")) + " " + root.scBrand(service.provider.displayName) : ""
                        font: messageOneFont.font
                        color: Style.font02Color

                        AIRFont {
                            id: messageOneFont
                            family: root.robotoLightFontLoader.name
                            pointSizeF: 20
                        }
                    }

                    Text {
                        id: messageTwo
                        objectName: "StreamingAcceptDenyDialog_MessageTwo"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 900
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        horizontalAlignment: Text.AlignHCenter
                        text: (Math.scI18n ? Math.scI18n.t("Ожидание подтверждения") : "Ожидание подтверждения")
                        font: messageTwoFont.font
                        color: Style.font02Color

                        AIRFont {
                            id: messageTwoFont
                            family: root.robotoLightFontLoader.name
                            pointSizeF: 20
                        }
                    }

                    Row {
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                        }

                        Button {
                            id: cancelButton
                            objectName: "StreamingAcceptDenyDialog_CancelButton"
                            width: 200
                            height: 60
                            enabled: true
                            text: (Math.scI18n ? Math.scI18n.t("ОТМЕНА") : "ОТМЕНА")
                            buttonFont.pointSizeF: 20
                            onClicked: acceptDeny.hide()
                        }
                    }
                }
            }
        }
    }
}
