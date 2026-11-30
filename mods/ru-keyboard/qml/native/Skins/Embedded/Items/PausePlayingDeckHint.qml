import QtQuick 2.12
import QtQml 2.7
import airQuick 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0

Rectangle {
    id: pausePlayingDeckHint
    objectName: "Deck_PausePlayingDeckHint"

    width: 100
    height: 100

    property int horizontalCenterHintOffset: 0
    property int verticalCenterHintOffset: 0

    property alias hintScale: hint.scale
    property alias hintWidth: hint.width
    property alias hintHeight: hint.height
    property alias hintRadius: hint.radius
    property alias hintPadding: hintText.padding
    property alias hintFontSize: needleFont.pointSizeF
    property alias hintVisible: hint.visible

    property bool show: false
    property bool showOnNextOrPreviousTrack: false
    property bool isPortrait: false

    readonly property QObjProperty pLockPlayingDeck: Planck.getProperty(
        "/Client/Preferences/Profile/Application/LockPlayingDeck"
    )
    readonly property bool lockPlayingDeck: pLockPlayingDeck.translator.string === "On"

    property alias deckIndexes: filterRepeater.model

    Repeater {
        id: filterRepeater
        Item {
            readonly property int deckIndex: modelData

            readonly property QObjProperty pPlayState: Planck.getProperty("/Engine/Deck%1/PlayState".arg(deckIndex))
            readonly property bool playState: pPlayState && pPlayState.translator ? pPlayState.translator.state : false
            readonly property bool deckProtected: lockPlayingDeck && playState

            Connections {
                target: Planck.getProperty("/Engine/Deck%1/Track/NextTrack".arg(deckIndex)).translator
                enabled: deckProtected
                function onStateRejected() {
                    showOnNextOrPreviousTrackAnimation.restart()
                }
            }

            Connections {
                target: Planck.getProperty("/Engine/Deck%1/Track/PreviousTrack".arg(deckIndex)).translator
                enabled: deckProtected
                function onStateRejected() {
                    showOnNextOrPreviousTrackAnimation.restart()
                }
            }
        }
    }

    SequentialAnimation {
        id: showOnNextOrPreviousTrackAnimation

        PropertyAction {
            target: pausePlayingDeckHint
            property: "showOnNextOrPreviousTrack"
            value: true
        }

        PauseAnimation {
            duration: 1000
        }

        PropertyAction {
            target: pausePlayingDeckHint
            property: "showOnNextOrPreviousTrack"
            value: false
        }
    }

    color: Style.opaqueBase01Color
    opacity: show || showOnNextOrPreviousTrack ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: 200
            easing.type: Easing.OutQuad
        }
    }

    Rectangle {
        id: hint
        objectName: "Hint"

        anchors {
            horizontalCenter: parent.horizontalCenter
            horizontalCenterOffset: pausePlayingDeckHint.horizontalCenterHintOffset
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: pausePlayingDeckHint.verticalCenterHintOffset
        }
        width: isPortrait ? 250 : 516
        height: isPortrait ? 220 : 92
        color: Style.systemBlue01Color
        antialiasing: true
        radius: 15

        Text {
            id: hintText
            objectName: "Hint_Text"
            anchors.centerIn: parent
            width: parent.width
            verticalAlignment: needleFont.descent / 2
            text: (Math.scI18n ? Math.scI18n.t("Остановите воспроизведение, чтобы включить") : "Остановите воспроизведение, чтобы включить")
            color: Style.font02Color
            font: needleFont.font
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            padding: 0

            AIRFont {
                id: needleFont
                pointSizeF: 30
                family: root.robotoRegularFontLoader.name
            }
        }
    }
}
