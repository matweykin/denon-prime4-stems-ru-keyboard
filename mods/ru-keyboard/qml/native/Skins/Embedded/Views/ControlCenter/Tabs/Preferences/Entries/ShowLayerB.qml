import QtQuick 2.15
import airQuick 1.0

import EngineOS.UI.Style 1.0
import Planck 1.0
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    readonly property ControllerConnectionHandler controllerConnectionHandler: PlanckGUI.controllerConnectionHandler
    readonly property bool controllerConnected: controllerConnectionHandler &&
        controllerConnectionHandler.isControllerConnected

    readonly property bool scIsPlayer: (Config.device.isPlayer || (typeof root !== "undefined" && root && root.scIsPlayerBoard) || ["JP07", "JP08", "JP13", "JP14"].indexOf(Config.device.name) >= 0)
    active: scIsPlayer && Config.audio.deck.hasLayers
    visible: active

    enabled: !controllerConnected

    sourceComponent: SwitchEntry {
        objectName: "Preferences_Entry"

        readonly property QObjProperty pShowLayerB: Planck.getProperty("/GUI/ShowLayerB")

        Timer {
            id: antiSpamTimer
            interval: 500
        }

        AIRMouseEventBlocker {
            enabled: antiSpamTimer.running
        }

        text: scIsPlayer ? (Math.scI18n ? Math.scI18n.t("Слой B") : "Слой B") : (Math.scI18n ? Math.scI18n.t("Деки 3/4") : "Деки 3/4")
        checked: pShowLayerB.translator.state
        onClicked: {
            pShowLayerB.translator.state = !pShowLayerB.translator.state

            checked = pShowLayerB.translator.state
            checked = Qt.binding(function () {
                return pShowLayerB.translator.state
            })

            antiSpamTimer.running = true
        }

        accessory: Text {
            objectName: "dualDeckHintText"
            text: (Math.scI18n ? Math.scI18n.t("Включить для режима Dual Deck") : "Включить для режима Dual Deck")
            visible: !pShowLayerB.translator.state
            font: Style.fontH2
            color: Style.systemRed01Color
        }
    }
}
