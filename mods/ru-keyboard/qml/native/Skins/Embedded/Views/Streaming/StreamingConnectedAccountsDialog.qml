import QtQuick 2.0
import airQuick 1.0
import Planck 1.0
import StateMap 1.0

import EngineOS.UI.Style 1.0
import "../../Items"
import "../../Items/Base"

Loader {
    id: service

    readonly property QObjProperty pShowConnectedAccountsPanel: Planck.getProperty(
        "/Client/Librarian/Streaming/ShowConnectedAccountsPanel"
    )
    readonly property bool showLoginPanel: pShowConnectedAccountsPanel &&
        pShowConnectedAccountsPanel.translator &&
        pShowConnectedAccountsPanel.translator.state

    readonly property StreamingInterfaceController controller: Planck.librarianController.streamingInterfaceController
    readonly property StreamingConnectedAccountsController connectedAccountsController: Planck.librarianController
        .streamingConnectedAccountsController
    property StreamingProviderInterface provider: null
    property string qrCode: ""
    property string displayUrl: ""
    readonly property bool isAppleMusic: provider && provider.providerType === "AppleMusic"

    anchors.fill: parent
    visible: showLoginPanel

    onVisibleChanged: {
        if (!visible) {
            connectedAccountsController.cancelConnectAccount()
        }
    }

    sourceComponent: OverlayWithHeader {
        id: connectedAccounts
        objectName: "StreamingConnectedAccountsDialog"
        anchors.fill: parent
        decorator: ""
        pShow: service.pShowConnectedAccountsPanel

        onCrossClicked: function () {
            if (pShow.translator.state) {
                pShow.translator.state = false
            }
            controller.restorePreviouslySelectedSource()
        }

        Connections {
            target: service.connectedAccountsController
            function onShowConnectedAccountsDialog(provider, qrCode, displayUrl) {
				if (root.scQuiet() || root.scUnasked(provider)) return
                service.provider = provider
                service.qrCode = qrCode
                service.displayUrl = displayUrl
                pShow.translator.state = true
            }
            function onHideConnectedAccountsDialog() {
                if (pShow.translator.state) {
                    pShow.translator.state = false
                }
            }
        }

        contentComponent: Item {
            Column {
                anchors {
                    bottom: qrCodeBackground.top
                    bottomMargin: 22
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: 20

                StreamingLogo {
                    objectName: "StreamingConnectedAccountsDialog_LogoImage"
                    width: 430
                    height: 100
                    anchors.horizontalCenter: parent.horizontalCenter

                    color: Style.icon01Color
                    provider: service.provider
                    imageType: StreamingLogo.ImageType.Horizontal_Large
                }

                PairingMessageText {
                    objectName: "StreamingConnectedAccountsDialog_PairingMessageText1"
                    id: messageOne
                    text: service.provider ? `Подключите ${service.provider.displayName} к профилю Engine DJ` : ""
                    font: Style.fontH1
                }
            }

            Rectangle {
                id: qrCodeBackground
                width: 240
                height: 240
                radius: 39
                anchors {
                    centerIn: parent
                    verticalCenterOffset: -(connectedAccounts.headerHeight / 2)
                }

                LinearGradient {
                    anchors.fill: qrCodeBackground
                    source: qrCodeBackground
                    start: Qt.point(0, 0)
                    end: Qt.point(qrCodeBackground.width, qrCodeBackground.height)
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: isAppleMusic ? Style.icon02Color : Style.qrCodeGradientStartColor
                        }
                        GradientStop {
                            position: 1.0
                            color: isAppleMusic ? Style.icon02Color : Style.qrCodeGradientEndColor
                        }
                    }
                }

                ColoredImage {
                    objectName: "StreamingConnectedAccountsDialog_QrCode"
                    id: qrCodeImage
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: service.qrCode
                    height: 165
                    width: 165
                    color: isAppleMusic ? Style.fontInverted02Color : Style.qrCodeColor
                }

                ColoredImage {
                    id: engineIcon
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: Qt.resolvedUrl("../../img/icon-engine/icon-engine@2x.png")
                    height: 70
                    width: 70
                    color: isAppleMusic ? Style.fontInverted02Color : Style.qrCodeColor
                }
            }

            PairingMessageText {
                objectName: "StreamingConnectedAccountsDialog_PairingMessageText2"
                id: messageTwo
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: qrCodeBackground.bottom
                    topMargin: 22
                }
                text: (Math.scI18n ? Math.scI18n.t("Или откройте сайт ") : "Или откройте сайт ") + service.displayUrl + " для подключения сервисов"
                font: Style.fontH1
            }
        }
    }
}
