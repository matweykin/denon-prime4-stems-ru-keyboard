import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import EngineOS.UI.Controls
import EngineOS.UI.Style
import Embedded
import EngineOS.UI.CompositeControls
import UIKit.Elements as Elements

import Planck

Control {
    id: microDeck

    objectName: "MicroDeck"

    required property int deckIndex
    required property bool deckLoaded
    required property bool lineIn
    required property bool computer
    required property string loadedDeckAlbumArtPath
    required property string loadedDeckSongName
    required property real loadedDeckSongPosition

    property bool activeDeck: true
    property bool greyOut: false
    property bool selected: false
    property bool isBluetoothDeck: PlanckGUI.views.bluetoothDeck &&
        PlanckGUI.views.bluetoothDeck.deckIndex === microDeck.deckIndex
    property bool headerTextVisible: false
    property bool contentTextVisible: true
    property bool albumArtVisible: true
    property bool keyInfoVisible: true
    property string text: ""
    property int deckIndicatorHeight: 4

    implicitWidth: 300
    implicitHeight: 80

    topPadding: 12 + deckIndicatorHeight
    rightPadding: 12
    leftPadding: 12

    contentItem: ColumnLayout {
        spacing: 0

        ScrollableText {
            id: header

            Layout.fillWidth: true
            Layout.preferredHeight: 16

            text: microDeck.text
            scroll: true
            color: Style.font01Color
            font: Style.fontH4
            visible: microDeck.headerTextVisible
        }

        RowLayout {
            Layout.fillHeight: true
            Layout.fillWidth: true

            spacing: 8

            Image {
                id: albumArt
                property int scArtTick: 0
                Timer {
                    interval: 500; repeat: true
                    running: albumArt.visible && (typeof root !== "undefined" && root && root.scDeckArtUrl) && root.scDeckArtPending(microDeck.deckIndex, microDeck.loadedDeckAlbumArtPath, albumArt.source)
                    onTriggered: albumArt.scArtTick = (albumArt.scArtTick + 1) & 0xffff
                }
                objectName: "MicroDeck_AlbumArt"
                Layout.fillHeight: true
                Layout.minimumWidth: height
                Layout.maximumWidth: height
                Layout.rightMargin: 4
                visible: false
            }

            ColoredImage {
                id: coloredImage
                objectName: "MicroDeck_ColoredImage"
                Layout.fillHeight: true
                Layout.minimumWidth: height
                Layout.maximumWidth: height
                Layout.rightMargin: 4
                color: Style.icon02Color
                visible: false
            }

            ScrollableText {
                id: contentText

                objectName: "ContentText"

                Layout.fillWidth: true
                Layout.fillHeight: true

                text: microDeck.text
                scroll: true
                color: Style.font02Color
                font: Style.fontH1
                visible: microDeck.contentTextVisible
            }

            TimeInfo {
                id: timeInfo

                Layout.fillHeight: true
                Layout.rightMargin: 8

                textAligned: Text.AlignHCenter
                showMilliseconds: false
                timeFont: Style.fontH1
                floatFont: Style.fontH1
                deckIndex: microDeck.deckIndex
                infinitySignScale: 0.3
            }

            Elements.Separator {
                visible: keyInfo.visible
            }

            KeyInfo {
                id: keyInfo
                objectName: "MicroDeck_KeyInfo"

                Layout.fillHeight: true
                Layout.preferredWidth: 48

                enabled: false
                deckIndex: microDeck.deckIndex
                font: Style.fontH1
                icon.visible: false
                property var deckview: PlanckGUI.views.performanceViewController.deckController.deckViews[
                    microDeck.deckIndex - 1
                ]
                property var keyController: keyInfo.deckIndex > 0 ? deckview && deckview.keyEditor : null
                keyEditorController: keyController ?? null
            }

            Elements.Separator {
                visible: bpmInfo.visible
            }

            BpmInfo {
                id: bpmInfo
                objectName: "MicroDeck_BpmInfo"
                Layout.leftMargin: 8
                Layout.bottomMargin: 1

                deckIndex: microDeck.deckIndex
                tappable: false
                font: Style.fontH1
            }

            Elements.Separator {
                visible: coloredImage.visible && !contentText.visible && extraInfo1.visible
            }

            Text {
                id: extraInfo1
                objectName: "MicroDeck_ExtraInfo1"
                Layout.fillHeight: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8

                verticalAlignment: Text.AlignVCenter
                color: Style.font02Color
                font: Style.fontH1
                visible: false
            }

            Elements.Separator {
                visible: extraInfo2.visible
            }

            Text {
                id: extraInfo2
                objectName: "MicroDeck_ExtraInfo2"
                Layout.fillHeight: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8

                verticalAlignment: Text.AlignVCenter
                color: Style.font02Color
                font: Style.fontH1
                visible: false
            }
        }

        Item {
            Layout.preferredHeight: (header.visible ? 0 : 12) + progressBar.height
            Layout.fillWidth: true

            ProgressBar {
                id: progressBar
                objectName: "MicroDeck_ProgressBar"

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 4

                progressBarColor: Style.icon02Color
                progressBarBackgroundColor: Style.disabled01Color
            }
        }
    }

    background: DeckColor {
        id: deckColor
        objectName: "MicroDeck_DeckColor"
        deckIndex: microDeck.deckIndex
        activeDeck: microDeck.activeDeck
        greyOut: microDeck.greyOut
        selected: microDeck.selected
    }

    TrackEndFlashWarning {
        deckIndex: microDeck.deckIndex
    }

    states: [
        State {
            id: computerState

            name: "Computer"
            when: microDeck.computer && !microDeck.deckLoaded

            PropertyChanges {
                target: microDeck
                text: (Math.scI18n ? Math.scI18n.t("Компьютер") : "Компьютер")
            }
            PropertyChanges {
                target: coloredImage
                visible: true
                source: "qrc:/Skins/UIKit/Icons/Computer.png"
            }
            PropertyChanges {
                target: keyInfo
                visible: false
            }
            PropertyChanges {
                target: timeInfo
                visible: false
            }
            PropertyChanges {
                target: bpmInfo
                visible: false
            }
            PropertyChanges {
                target: progressBar
                visible: false
            }
        },
        State {
            id: lineInState

            name: "LineIn"
            when: microDeck.lineIn

            PropertyChanges {
                target: microDeck
                text: (Math.scI18n ? Math.scI18n.t("Line In") : "Line In")
            }
            PropertyChanges {
                target: coloredImage
                visible: true
                source: "qrc:/Skins/UIKit/Icons/LineIn.png"
            }
            PropertyChanges {
                target: keyInfo
                visible: false
            }
            PropertyChanges {
                target: timeInfo
                visible: false
            }
            PropertyChanges {
                target: bpmInfo
                visible: false
            }
            PropertyChanges {
                target: progressBar
                visible: false
            }
        },
        State {
            id: playlistState

            name: "Playlist"
            when: playlistState.isPlaylistDeck

            readonly property PlaylistDeckInterface playlistDeck: PlanckGUI.views.playlistDeck
            readonly property PlaylistViewInterface playlistView: playlistDeck && playlistDeck.playlist

            readonly property int playlistDeckIndex: playlistView ? playlistView.playlistDeckIndex : -1
            readonly property bool isPlaylistDeck: playlistView &&
                playlistView.isOpen &&
                deckIndex === playlistDeckIndex

            PropertyChanges {
                target: microDeck
                text: playlistState.playlistView.playlistName
            }
            PropertyChanges {
                target: coloredImage
                visible: true
                source: "qrc:/Skins/UIKit/Icons/PlayAsPlaylist.png"
            }
            PropertyChanges {
                target: keyInfo
                visible: false
            }
            PropertyChanges {
                target: timeInfo
                visible: false
            }
            PropertyChanges {
                target: bpmInfo
                visible: false
            }
            PropertyChanges {
                target: extraInfo1
                visible: true
                text: `${PlanckGUI.views.playlistDeck.playlist.trackIndex + 1}/${PlanckGUI.views.playlistDeck.playlist.trackCount}`
            }
            PropertyChanges {
                target: extraInfo2
                visible: true
                text: PlanckGUI.views.playlistDeck.playlist.timeRemainingLabel
            }
            PropertyChanges {
                target: progressBar
                visible: true
                value: PlanckGUI.views.playlistDeck.playlist.trackProgress
            }
        },
        State {
            id: bluetooth

            name: "Bluetooth"
            when: microDeck.isBluetoothDeck

            readonly property BluetoothControllerInterface bluetoothController: Planck.bluetooth
            readonly property BluetoothDeckInterface bluetoothDeck: PlanckGUI.views.bluetoothDeck
            readonly property bool isBluetoothDeck: bluetoothController &&
                bluetoothDeck &&
                bluetoothDeck.deckIndex === deckIndex

            PropertyChanges {
                target: microDeck
                text: bluetooth.bluetoothDeck.deviceName
            }
            PropertyChanges {
                target: coloredImage
                visible: true
                source: "qrc:/Skins/UIKit/Icons/Bluetooth.png"
            }
            PropertyChanges {
                target: keyInfo
                visible: false
            }
            PropertyChanges {
                target: timeInfo
                visible: false
            }
            PropertyChanges {
                target: bpmInfo
                visible: false
            }
            PropertyChanges {
                target: extraInfo1
                visible: true
                text: PlanckGUI.views.bluetoothDeck.trackTimeRemaining
            }
            PropertyChanges {
                target: progressBar
                visible: true
                value: PlanckGUI.views.bluetoothDeck.trackProgress
            }
        },
        State {
            name: "Empty"
            when: !microDeck.deckLoaded

            PropertyChanges {
                target: microDeck
                text: `${Config.device.isPlayer ? "Layer" : "Deck"} ${Config.device.isPlayer ? (microDeck.deckIndex === 1 ? "A" : "B") : microDeck.deckIndex}`
            }
            PropertyChanges {
                target: albumArt
                visible: microDeck.albumArtVisible
                source: "qrc:/AlbumArtPlaceholder.png"
            }
            PropertyChanges {
                target: keyInfo
                visible: false
            }
            PropertyChanges {
                target: timeInfo
                visible: false
            }
            PropertyChanges {
                target: bpmInfo
                visible: false
            }
            PropertyChanges {
                target: progressBar
                visible: true
            }
        },
        State {
            id: loadedState
            name: "Loaded"
            when: microDeck.deckLoaded

            PropertyChanges {
                target: microDeck
                text: (typeof root !== "undefined" && root && root.scFourDeckRole ? microDeck.deckIndex + " · " : "") + (typeof root !== "undefined" && root && root.scFourDeckRole && root.scShadowHeadOf(microDeck.deckIndex).title || microDeck.loadedDeckSongName)
            }
            PropertyChanges {
                target: albumArt
                visible: microDeck.albumArtVisible
                source: (typeof root !== "undefined" && root && root.scDeckArtUrl) ? root.scDeckArtUrl(microDeck.deckIndex, microDeck.loadedDeckAlbumArtPath, albumArt.scArtTick, microDeck.loadedDeckSongName) : microDeck.loadedDeckAlbumArtPath
            }
            PropertyChanges {
                target: keyInfo
                visible: microDeck.keyInfoVisible
            }
            PropertyChanges {
                target: timeInfo
                visible: true
            }
            PropertyChanges {
                target: bpmInfo
                visible: true
            }
            PropertyChanges {
                target: progressBar
                visible: true
                value: microDeck.loadedDeckSongPosition
            }
        }
    ]
}
