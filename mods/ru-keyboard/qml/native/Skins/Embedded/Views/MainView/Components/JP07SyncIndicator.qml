import QtQuick 2.15
import QtQuick.Layouts 1.12

import Planck 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0

import Embedded

Loader {
    id: syncIndicator

    required property int deckIndex
    property PhaseMeterViewControllerInterface controller: PlanckGUI.views.getPhaseMeter(syncIndicator.deckIndex - 1)
    readonly property bool displayPhaseMeter: (typeof root !== "undefined" && root && root.scShadowHeadOf && typeof root.scShadowHeadOf(deckIndex).phaseMeter === "boolean" ? root.scShadowHeadOf(deckIndex).phaseMeter : (!!controller && controller.enabled))

    readonly property QObjProperty pDeckIsMaster: Planck.getProperty("/Engine/Deck%1/DeckIsMaster".arg(deckIndex))
    property bool isMaster: (typeof root !== "undefined" && root && root.scShadowHeadOf && typeof root.scShadowHeadOf(deckIndex).master === "boolean" ? root.scShadowHeadOf(deckIndex).master : (pDeckIsMaster.translator && pDeckIsMaster.translator.state))

    property font leadTextFont: Style.fontH3

    property Component beatKeeperComponent: ColumnLayout {
        Layout.margins: 2
        id: beatKeeperContainer

        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 2

        BeatKeeper {
            objectName: "Deck_BeatKeeper_Master"
            id: masterBeatKeeper

            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            property QObjProperty pSyncType: Planck.getProperty("/Engine/Sync/Network/SyncType")
            readonly property bool isAbletonLink: pSyncType && pSyncType.translator
                ? pSyncType.translator.string == "Ableton Link"
                : false
            property QObjProperty pBeatNumber: Planck.getProperty("/Engine/BeatKeeper/SyncBeatNumber")

            beatNumber: pBeatNumber && pBeatNumber.translator ? pBeatNumber.translator.unnormalized : -1.0
            beatColor: isAbletonLink ? Style.abletonLinkYellow02Color : Style.active01Color
        }

        BeatKeeper {
            objectName: "Deck_BeatKeeper_Follow"
            id: beatKeeper
            spacing: 2
            Layout.fillWidth: true
            Layout.fillHeight: true

            property QObjProperty pBeatNumber: Planck.getProperty(
                "/Engine/Deck%1/BeatNumber".arg(syncIndicator.deckIndex)
            )

            beatNumber: pBeatNumber && pBeatNumber.translator ? pBeatNumber.translator.unnormalized : -1.0
            beatColor: Style.icon02Color
        }
    }

    property Component phaseMeterComponent: PhaseMeter {
        id: phaseMeter

        Layout.fillWidth: true
        Layout.fillHeight: true

        deckIndex: syncIndicator.deckIndex
    }

    property Component leadLabelComponent: RowLayout {
        Layout.margins: 2
        id: leadLabelContainer

        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            color: Style.surface03Color
            height: 4
        }

        Text {
            text: "ВЕДУЩАЯ"
            color: Style.font01Color
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: 1
            verticalAlignment: Text.AlignVCenter
            font: syncIndicator.leadTextFont
            width: 45
            objectName: "SyncLeadText"
        }

        Rectangle {
            Layout.fillWidth: true
            color: Style.surface03Color
            height: 4
        }
    }

    sourceComponent: isMaster
        ? leadLabelComponent
        : syncIndicator.displayPhaseMeter
          ? phaseMeterComponent
          : beatKeeperComponent
}
