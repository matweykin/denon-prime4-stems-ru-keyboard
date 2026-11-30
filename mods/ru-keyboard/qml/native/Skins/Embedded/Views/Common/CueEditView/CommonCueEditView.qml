import QtQuick 2.0
import Planck 1.0
import StateMap 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0
import "../../../Items"

Rectangle {
    id: cueEditView
    objectName: "CueEditView"

    color: Style.surface01Color

    property int buttonWidth: 170
    property int buttonHeight: 80
    property real imageScale: 1
    property int horizontalLayoutOffset: 0

    property int deckIndex: 1
    onDeckIndexChanged: close()

    property QObjProperty pShowCueEdit: Planck.getProperty("/GUI/ShowCueEdit%1".arg(deckIndex))
    property bool showCueEdit: pShowCueEdit && pShowCueEdit.translator ? pShowCueEdit.translator.state : false

    readonly property QObjProperty pLine: Planck.getProperty("/Engine/Mixer/Channel%1/Line".arg(deckIndex))
    readonly property bool line: pLine.translator && pLine.translator.state

    property AIRFont gridEditButtonFont: AIRFont {
        pointSizeF: 25
        family: root.robotoRegularFontLoader.name
        capitalization: Font.AllUppercase
    }

    QmlPropertyObserver {
        stateMap: Planck.stateMap()
        onPropertyStateChanged: cueEditView.close()
        enabled: cueEditView.showCueEdit
        paths: [
            "/Engine/Deck%1/LoadToDeck".arg(cueEditView.deckIndex),
            "/Engine/Deck%1/Track/Unload".arg(cueEditView.deckIndex),
            "/Engine/Mixer/Channel%1/Line".arg(cueEditView.deckIndex),
            "/GUI/Decks/Deck/Layer",
            "/GUI/ShowBrowseView",
        ]
    }

    QmlPropertyFilter {
        filterProperty: pShowCueEdit
        active: (Planck.getProperty("/GUI/ShowBrowseView").translator.state && !showCueEdit) || line
    }

    function close() {
        cueShiftOffset = 0
        if (showCueEdit) {
            pShowCueEdit.translator.state = false
        }
    }

    property int cueShiftOffset: 0

    function shiftAllCues(amount) {
        for (let i = 0; i < 8; i++) {
            const pCueExists = Planck.getProperty("/Engine/Deck%1/Track/QuickCue%2Exists".arg(deckIndex).arg(i + 1))
            if (pCueExists && pCueExists.translator && pCueExists.translator.state === true) {
                const pCueStart = Planck.getProperty(
                    "/Engine/Deck%1/Track/QuickCue%2Position".arg(deckIndex).arg(i + 1)
                )
                const pCueSetStart = Planck.getProperty(
                    "/Engine/Deck%1/Track/QuickCue%2SetPosition".arg(deckIndex).arg(i + 1)
                )

                if (pCueStart && pCueStart.translator && pCueSetStart && pCueSetStart.translator) {
                    pCueSetStart.translator.value = pCueStart.translator.value + amount
                }
            }

            const pLoopExists = Planck.getProperty("/Engine/Deck%1/Track/LoopRegionFilled%2".arg(deckIndex).arg(i + 1))
            if (pLoopExists && pLoopExists.translator && pLoopExists.translator.state === true) {
                const pLoopIn = Planck.getProperty(
                    "/Engine/Deck%1/Track/LoopRegionInPosition%2".arg(deckIndex).arg(i + 1)
                )
                const pLoopOut = Planck.getProperty(
                    "/Engine/Deck%1/Track/LoopRegionOutPosition%2".arg(deckIndex).arg(i + 1)
                )

                const pLoopSetIn = Planck.getProperty(
                    "/Engine/Deck%1/Track/LoopRegionSetInPosition%2".arg(deckIndex).arg(i + 1)
                )
                const pLoopSetOut = Planck.getProperty(
                    "/Engine/Deck%1/Track/LoopRegionSetOutPosition%2".arg(deckIndex).arg(i + 1)
                )

                if (pLoopIn &&
                    pLoopIn.translator &&
                    pLoopOut &&
                    pLoopOut.translator &&
                    pLoopSetIn &&
                    pLoopSetIn.translator &&
                    pLoopSetOut &&
                    pLoopSetOut.translator) {
                    pLoopSetIn.translator.value = pLoopIn.translator.value + amount
                    pLoopSetOut.translator.value = pLoopOut.translator.value + amount
                }
            }
        }

        cueShiftOffset += amount
    }

    function resetAllCues() {
        shiftAllCues(-cueShiftOffset)
        cueShiftOffset = 0
    }

    AIRMouseEventBlocker {}

    Row {
        spacing: 2
        anchors {
            centerIn: parent
            horizontalCenterOffset: parent.horizontalLayoutOffset
        }

        MouseArea {
            objectName: "CloseCueEditButton"
            width: cueEditView.buttonWidth
            height: cueEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter

            onClicked: cueEditView.close()

            CueEditTextButtonLayer {
                text: (Math.scI18n ? Math.scI18n.t("ЗАКРЫТЬ") : "ЗАКРЫТЬ")
                font: gridEditButtonFont.font
            }
        }

        AIRButton {
            objectName: "ResetGridButton"
            width: cueEditView.buttonWidth
            height: cueEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            enabled: cueShiftOffset != 0
            onClicked: resetAllCues()

            CueEditTextButtonLayer {
                text: (Math.scI18n ? Math.scI18n.t("СБРОС") : "СБРОС")
                font: gridEditButtonFont.font
            }
        }

        AIRButton {
            objectName: "OffsetPhaseBackwardButton"
            width: cueEditView.buttonWidth
            height: cueEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            enabled: true

            Timer {
                id: leftHoldTimer
                interval: 50
                onTriggered: shiftAllCues(-50)
                repeat: true
                triggeredOnStart: true
            }

            onPressed: leftHoldTimer.start()
            onReleased: leftHoldTimer.stop()

            readonly property QObjProperty pShiftAllCuesLeft: Planck.getProperty(
                "/Engine/Deck%1/Track/ShiftAllCuesLeft".arg(deckIndex)
            )
            readonly property bool shiftAllCuesLeft: pShiftAllCuesLeft.translator && pShiftAllCuesLeft.translator.state
            onShiftAllCuesLeftChanged: {
                if (shiftAllCuesLeft) leftHoldTimer.start()
                else leftHoldTimer.stop()
            }

            CueEditImageButtonLayer {
                image: Qt.resolvedUrl("img/icon_shiftdownbeat_backward.png")
                imageScale: cueEditView.imageScale
            }
        }

        AIRButton {
            objectName: "OffsetPhaseForwardButton"
            width: cueEditView.buttonWidth
            height: cueEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            enabled: true

            Timer {
                id: rightHoldTimer
                interval: 50
                onTriggered: shiftAllCues(50)
                repeat: true
                triggeredOnStart: true
            }

            onPressed: rightHoldTimer.start()
            onReleased: rightHoldTimer.stop()

            readonly property QObjProperty pShiftAllCuesRight: Planck.getProperty(
                "/Engine/Deck%1/Track/ShiftAllCuesRight".arg(deckIndex)
            )
            readonly property bool shiftAllCuesRight: pShiftAllCuesRight.translator &&
                pShiftAllCuesRight.translator.state
            onShiftAllCuesRightChanged: {
                if (shiftAllCuesRight) rightHoldTimer.start()
                else rightHoldTimer.stop()
            }

            CueEditImageButtonLayer {
                image: Qt.resolvedUrl("img/icon_shiftdownbeat_forward.png")
                imageScale: cueEditView.imageScale
            }
        }
    }
}
