import QtQuick 2.0
import Planck 1.0
import StateMap 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0
import "../../../Items"

Rectangle {
    id: gridEditView
    objectName: "GridEditView"

    color: Style.base01Color

    property int deckIndex: 1
    onDeckIndexChanged: close()

    property bool deckLoaded: false

    readonly property QObjProperty pTrackDeckEditBPM: Planck.getProperty("/GUI/TrackDeckEditBPM%1".arg(deckIndex))
    readonly property bool trackDeckEditBPM: pTrackDeckEditBPM && pTrackDeckEditBPM.translator
        ? pTrackDeckEditBPM.translator.state
        : false

    readonly property QObjProperty pLine: Planck.getProperty("/Engine/Mixer/Channel%1/Line".arg(deckIndex))
    readonly property bool line: pLine.translator && pLine.translator.state

    property int buttonWidth: 170
    property int buttonHeight: 80
    property real imageScale: 1
    property int horizontalLayoutOffset: 0

    property AIRFont gridEditButtonFont: AIRFont {
        pointSizeF: 25
        family: root.robotoRegularFontLoader.name
        capitalization: Font.AllUppercase
    }

    QmlPropertyObserver {
        stateMap: Planck.stateMap()
        onPropertyStateChanged: gridEditView.close()
        enabled: gridEditView.trackDeckEditBPM
        paths: [
            "/Engine/Deck%1/LoadToDeck".arg(gridEditView.deckIndex),
            "/Engine/Deck%1/Track/Unload".arg(gridEditView.deckIndex),
            "/Engine/Mixer/Channel%1/Line".arg(gridEditView.deckIndex),
            "/GUI/ShowBrowseView",
        ]
    }

    QmlPropertyFilter {
        filterProperty: pTrackDeckEditBPM
        active: (Planck.getProperty("/GUI/ShowBrowseView").translator.state && !trackDeckEditBPM) ||
            !parent.deckLoaded ||
            line
    }

    function close() {
        if (trackDeckEditBPM) {
            pTrackDeckEditBPM.translator.state = false
        }
    }

    AIRMouseEventBlocker {}

    Row {
        id: layout
        anchors {
            centerIn: parent
            horizontalCenterOffset: parent.horizontalLayoutOffset
        }

        spacing: 2

        AIRActionButton {
            objectName: "ResetGridButton"
            width: gridEditView.buttonWidth
            height: gridEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            prop: Planck.getProperty("/Engine/Deck%1/Track/ResetTempo".arg(gridEditView.deckIndex))
            GridEditTextButtonLayer {
                text: (Math.scI18n ? Math.scI18n.t("СБРОС") : "СБРОС")
                font: gridEditButtonFont.font
            }
        }

        AIRHoldButton {
            objectName: "OffsetPhaseBackwardButton"
            width: gridEditView.buttonWidth
            height: gridEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            prop: Planck.getProperty("/Engine/Deck%1/Track/OffsetPhaseBackward".arg(gridEditView.deckIndex))
            GridEditImageButtonLayer {
                image: Qt.resolvedUrl("img/icon_shiftdownbeat_backward.png")
                imageScale: gridEditView.imageScale
            }
        }

        AIRHoldButton {
            objectName: "OffsetPhaseForwardButton"
            width: gridEditView.buttonWidth
            height: gridEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            prop: Planck.getProperty("/Engine/Deck%1/Track/OffsetPhaseForward".arg(gridEditView.deckIndex))
            GridEditImageButtonLayer {
                image: Qt.resolvedUrl("img/icon_shiftdownbeat_forward.png")
                imageScale: gridEditView.imageScale
            }
        }

        AIRActionButton {
            objectName: "HalveTempoButton"
            width: gridEditView.buttonWidth
            height: gridEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            prop: Planck.getProperty("/Engine/Deck%1/Track/HalveTempo".arg(gridEditView.deckIndex))
            GridEditTextButtonLayer {
                text: "/2"
                font: gridEditButtonFont.font
            }
        }

        AIRActionButton {
            objectName: "DoubleTempoButton"
            width: gridEditView.buttonWidth
            height: gridEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            prop: Planck.getProperty("/Engine/Deck%1/Track/DoubleTempo".arg(gridEditView.deckIndex))
            GridEditTextButtonLayer {
                text: "X2"
                font: gridEditButtonFont.font
            }
        }

        MouseArea {
            objectName: "CloseGridEditButton"
            width: gridEditView.buttonWidth
            height: gridEditView.buttonHeight
            anchors.verticalCenter: parent.verticalCenter
            onClicked: gridEditView.close()

            GridEditTextButtonLayer {
                text: (Math.scI18n ? Math.scI18n.t("ГОТОВО") : "ГОТОВО")
                font: gridEditButtonFont.font
            }
        }
    }
}
