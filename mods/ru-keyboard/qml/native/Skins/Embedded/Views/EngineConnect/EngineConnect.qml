import QtQuick 2.0
import Planck 1.0
import StateMap 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0

import Embedded

OverlayWithHeader {
    id: driveSelectDialog
    pShow: Planck.getProperty("/GUI/Scripted/ShowEngineConnect")
    headline: (Math.scI18n ? Math.scI18n.t("ENGINE CONNECT") : "ENGINE CONNECT")
    iconSource: Qt.resolvedUrl("./img/EngineLogo.png")

    readonly property QObjProperty pStartConnectTo: Planck.getProperty("/Client/EngineConnect/StartConnectTo")
    readonly property string startConnectTo: pStartConnectTo && pStartConnectTo.translator
        ? pStartConnectTo.translator.string
        : ""

    onStartConnectToChanged: {
        if (startConnectTo.length > 0) {
            show()
        } else {
            hide()
        }
    }

    Component.onCompleted: {
        Planck.createProperty("ShowEngineConnect", false, 1)

        if (startConnectTo.length > 0) {
            show()
        } else {
            hide()
        }
    }

    contentComponent: Item {
        Column {
            y: -7 // this obfuscates issues with the Roboto font which is not top aligned, the top of the font however is suppose to align with other CommonDialogs
            Text {
                text: (Math.scI18n ? Math.scI18n.t("НАЗНАЧЕНИЕ КАНАЛА") : "НАЗНАЧЕНИЕ КАНАЛА")
                color: Style.active01Color
                font: headerFont.font

                property AIRFont headerFont: AIRFont {
                    pointSizeF: 25
                    family: root.robotoRegularFontLoader.name
                    capitalization: Font.AllUppercase
                }
            }

            Item {
                width: 1
                height: 7
            }

            Column {
                id: layerLayout
                spacing: 7

                readonly property int numberOfAvailableDecks: (Config.device.isPlayer || (typeof root !== "undefined" && root && root.scIsPlayerBoard) || ["JP07", "JP08", "JP13", "JP14"].indexOf(Config.device.name) >= 0) ? 2 : Config.audio.numberOfDecks
                readonly property int numberOfCurrentlyAvailableDecks: Planck.getProperty("/GUI/Decks/Decks").translator
                    .numEntries

                Repeater {
                    model: layerLayout.numberOfAvailableDecks

                    Layer {
                        mixerUuid: driveSelectDialog.startConnectTo
                        deckLayerIndex: index
                        readonly property var scLayerTr: {
                            const p = Planck.getProperty("/GUI/Decks/Deck/Layer")
                            if (p && p.translator) return p.translator
                            const role = typeof root !== "undefined" && root && root.scFourDeckRole ? root.scFourDeckRole : ""
                            if (!role) return null
                            const fb = Planck.getProperty(role === "24" || role === "2" ? "/GUI/Decks/DeckRight/Layer" : "/GUI/Decks/DeckLeft/Layer")
                            return fb && fb.translator ? fb.translator : null
                        }
                        deckLayer: enabled && scLayerTr && scLayerTr.numEntries - 1 >= index
                            ? (typeof root !== "undefined" && root && root.scFourDeckRole ? (deckLayerIndex === 0 ? "A" : "B") : scLayerTr.entries[deckLayerIndex])
                            : "-"
                        enabled: index <= layerLayout.numberOfCurrentlyAvailableDecks - 1
                        visible: enabled
                        readonly property int scColorDeck: typeof root !== "undefined" && root && root.scFourDeckRole
                            ? parseInt(root.scFourDeckRole[deckLayer === "A" ? 0 : root.scFourDeckRole.length - 1])
                            : (deckLayer === "A" ? 1 : 2)
                        readonly property QObjProperty pDeckColor: Planck.getProperty(
                            "/Engine/Deck%1/Color".arg(scColorDeck)
                        )
                        deckLabelColor: enabled && pDeckColor.translator
                            ? pDeckColor.translator.color
                            : Style.fontInverted02Color
                    }
                }
            }
        }

        Text {
            anchors {
                right: parent.right
                bottom: parent.bottom
                rightMargin: 20
                bottomMargin: 10
            }

            readonly property QObjProperty pVersionString: Planck.getProperty("/GUI/AutoUpdate/VersionString")
            text: pVersionString.translator ? pVersionString.translator.string : ""
            font: versionFont.font
            color: Style.font02Color

            property AIRFont versionFont: AIRFont {
                pointSizeF: 49
                family: root.robotoRegularFontLoader.name
            }
        }
    }
}
