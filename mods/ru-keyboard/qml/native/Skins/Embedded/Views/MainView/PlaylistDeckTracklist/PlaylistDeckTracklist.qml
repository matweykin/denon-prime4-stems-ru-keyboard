import QtQuick 2.12
import QtQml 2.7
import Planck 1.0
import airQuick 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0

import Embedded

AIRColumnView {
    id: playlistDeckTracklist
    objectName: "PlaylistDeckTrackList"
    clip: true
    model: Planck.librarianController.playlistDeckController.collectionController.collectionModel
    selectionModel: Planck.librarianController.playlistDeckController.collectionController.collectionSelectionModel
    asynchronous: true
    rowHeight: 92
    selectedRowHeight: rowHeight
    rowSpacing: 4
    interactive: false
    onRowCountChanged: rowCount => {
        if (rowCount === 0) {
            updateVisibleRows()
        }
    }

    readonly property bool hasConnectionError: Planck.librarianController.playlistDeckController.hasConnectionError
    readonly property bool hasStreamingError: Planck.librarianController.playlistDeckController.hasStreamingError
    readonly property bool hasSubscriptionLevelTooLowError: Planck.librarianController.playlistDeckController
        .hasSubscriptionLevelTooLowError

    readonly property QObjProperty pCurrentIndex: Planck.getProperty(
        "/Client/Librarian/PlaylistDeck/Collection/CurrentIndex"
    )
    readonly property int currentIndex: pCurrentIndex.translator.unnormalized
    onCurrentIndexChanged: {
        if (currentRowIndex !== currentIndex) {
            currentRowIndex = currentIndex
        }
        contentY = currentRowIndex * (rowHeight + rowSpacing)
    }

    onCurrentRowIndexChanged: {
        if (currentIndex !== currentRowIndex) {
            pCurrentIndex.translator.unnormalized = currentRowIndex
        }
    }

    readonly property QObjProperty pCurrentTime: Planck.getProperty("/Client/Librarian/PlaylistDeck/CurrentTime")
    readonly property QObjProperty pRemainingTime: Planck.getProperty("/Client/Librarian/PlaylistDeck/RemainingTime")
    readonly property string currentTime: pCurrentTime && pCurrentTime.translator
        ? " " + pCurrentTime.translator.shortStringOptionalHourNormalized
        : ""
    readonly property string remainingTime: pRemainingTime && pRemainingTime.translator
        ? "-" + pRemainingTime.translator.shortStringOptionalHourNormalized
        : ""
    readonly property QObjProperty pTimeViewMode: Planck.getProperty("/Client/Librarian/PlaylistDeck/TimeViewMode")
    readonly property bool timeViewMode: pTimeViewMode && pTimeViewMode.translator
        ? pTimeViewMode.translator.state
        : false
    readonly property QObjProperty pTrackLength: Planck.getProperty("/Client/Librarian/PlaylistDeck/CurrentTrackLength")
    readonly property real trackLength: pTrackLength && pTrackLength.translator ? pTrackLength.translator.hundredth : 0
    readonly property real percentComplete: Planck.getProperty("/Client/Librarian/PlaylistDeck/TrackProgress")
        .translator.value
    readonly property string timeString: timeViewMode ? remainingTime : currentTime
    readonly property int deckIndex: Planck.getProperty("/Client/Librarian/PlaylistDeck/DeckIndex").translator
        .unnormalized

    MouseArea {
        id: timeViewModeMouseArea
        anchors.fill: parent
        enabled: playlistDeckTracklist.isPlaying
        onClicked: pTimeViewMode.translator.state = !pTimeViewMode.translator.state
    }

    rowDelegate: AIRColumnViewRow {
        id: row
        objectName: "PlaylistDeckTrack"
        color: Style.surface02Color
    }

    AIRFont {
        id: largeFont
        pointSizeF: 16
        family: root.robotoMediumFontLoader.name
    }

    AIRFont {
        id: largeRegularFont
        pointSizeF: 16
        family: root.robotoRegularFontLoader.name
    }

    AIRFont {
        id: smallFont
        pointSizeF: 15
        family: root.robotoRegularFontLoader.name
    }

    readonly property bool isPlaying: Planck.getProperty("/Client/Librarian/PlaylistDeck/PlayState").translator.state

    columns: [
        AIRColumnViewColumn {
            width: playlistDeckTracklist.width
            delegate: AIRColumnViewCell {
                Item {
                    id: infoColumn
                    objectName: "PlaylistDeckTrackInfoColumn"
                    anchors {
                        fill: parent
                        topMargin: 5
                        leftMargin: 14
                        rightMargin: 14
                    }

                    property string lengthTextString: "00:00"
                    property bool isDownloading: false
                    property bool isPreparingDownload: false
                    property real downloadProgress: 0.0
                    property bool isStreamingTrack: false
                    property int streamingFlags: 0
                    property bool fileMissing: false
                    property bool streamingTrackUnavailable: false
                    property string providerName: ""
                    property bool hasProviderSlot: true

                    Connections {
                        target: row
                        function onDataChanged() {
                            songTextItem.text = row.getStringData(AbstractCollectionModel.Song)
                            artistTextItem.text = row.getStringData(AbstractCollectionModel.Artist)
                            bpmTextItem.text = row.getStringData(AbstractCollectionModel.Bpm)
                            keyTextItem.text = row.getStringData(AbstractCollectionModel.Key)
                            infoColumn.lengthTextString = " " + row.getStringData(AbstractCollectionModel.Length)
                            infoColumn.isDownloading = row.getBoolData(AbstractCollectionModel.IsDownloading)
                            infoColumn.isPreparingDownload = row.getBoolData(
                                AbstractCollectionModel.IsPreparingDownload
                            )
                            infoColumn.downloadProgress = row.getFloatData(AbstractCollectionModel.DownloadProgress)
                            infoColumn.streamingFlags = row.getIntData(AbstractCollectionModel.StreamingFlags) || 0
                            infoColumn.isStreamingTrack =
                                infoColumn.streamingFlags & StreamingTrackFlags.IsStreamingTrack
                            infoColumn.fileMissing = row.getBoolData(AbstractCollectionModel.FileMissing)
                            infoColumn.streamingTrackUnavailable =
                                infoColumn.isStreamingTrack &&
                                infoColumn.streamingFlags & StreamingTrackFlags.IsUnavailableFromProvider
                            infoColumn.providerName = row.getStringData(AbstractCollectionModel.ProviderName)
                        }
                        function onIsCurrentRowChanged() {
                            infoColumn.lengthTextString = isCurrentRow
                                ? playlistDeckTracklist.timeString
                                : " " + row.getStringData(AbstractCollectionModel.Length)
                        }
                    }

                    Connections {
                        target: Planck.librarianController.playlistDeckController
                        function onProviderAvailableSlotUpdate(providerName, hasSlots) {
                            if (infoColumn.providerName === providerName) {
                                infoColumn.hasProviderSlot = hasSlots
                            }
                        }
                    }

                    ScrollableText {
                        id: songTextItem
                        objectName: "PlaylistDeckTrack_Title"
                        width: parent.width
                        height: 30
                        text: row.getStringData(AbstractCollectionModel.Song)
                        color: Style.font02Color
                        font: largeFont.font
                        textFormat: Text.PlainText
                        scroll: isCurrentRow
                    }

                    ScrollableText {
                        id: artistTextItem
                        objectName: "PlaylistDeckTrack_Artist"
                        anchors {
                            verticalCenter: parent.verticalCenter
                            verticalCenterOffset: -4
                        }
                        width: parent.width
                        height: 28
                        text: row.getStringData(AbstractCollectionModel.Artist)
                        color: Style.font01Color
                        font: smallFont.font
                        textFormat: Text.PlainText
                        scroll: isCurrentRow
                    }

                    Row {
                        visible: !infoColumn.isDownloading && !infoColumn.isPreparingDownload
                        anchors {
                            top: artistTextItem.bottom
                        }
                        spacing: 27

                        Text {
                            id: bpmTextItem
                            objectName: "PlaylistDeckTrack_BPM"
                            width: 32
                            text: row.getStringData(AbstractCollectionModel.Bpm)
                            color: Style.font02Color
                            font: largeFont.font
                            textFormat: Text.PlainText
                        }

                        Text {
                            id: keyTextItem
                            objectName: "PlaylistDeckTrack_Key"
                            width: 32
                            text: row.getStringData(AbstractCollectionModel.Key)
                            color: root.getColorForKey(text, Style.font02Color)
                            font: largeFont.font
                            textFormat: Text.PlainText
                        }

                        Loader {
                            x: 118
                            height: 12
                            sourceComponent: isCurrentRow ? playingTrackTimeText : lengthComponent
                        }

                        Component {
                            id: playingTrackTimeText

                            Flipable {
                                id: flipable
                                width: 32
                                property bool flipped: timeViewMode

                                front: Loader {
                                    anchors.fill: parent
                                    sourceComponent: lengthComponent
                                }
                                back: Loader {
                                    anchors.fill: parent
                                    sourceComponent: lengthComponent
                                }

                                transform: Rotation {
                                    id: rotation
                                    origin.x: flipable.width / 2
                                    origin.y: flipable.height / 2
                                    axis.x: 1
                                    axis.y: 0
                                    axis.z: 0
                                    angle: timeViewMode ? 180 : 0
                                }

                                states: State {
                                    name: "back"
                                    PropertyChanges {
                                        target: rotation
                                        angle: 180
                                    }
                                    when: flipable.flipped
                                }

                                transitions: Transition {
                                    NumberAnimation {
                                        target: rotation
                                        property: "angle"
                                        duration: 500
                                        easing.type: Easing.OutQuint
                                    }
                                }
                            }
                        }

                        Component {
                            id: lengthComponent
                            Item {
                                Text {
                                    id: lengthTextItem
                                    color: Style.font01Color
                                    text: infoColumn.lengthTextString
                                    font: largeRegularFont.font
                                    textFormat: Text.PlainText
                                    Connections {
                                        target: playlistDeckTracklist
                                        enabled: isCurrentRow
                                        function onTimeStringChanged() {
                                            lengthTextItem.text = playlistDeckTracklist.timeString
                                        }
                                    }
                                    Connections {
                                        target: infoColumn
                                        function onLengthTextStringChanged() {
                                            lengthTextItem.text = infoColumn.lengthTextString
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        visible: infoColumn.isDownloading || infoColumn.isPreparingDownload
                        id: downloadingTextItem
                        anchors {
                            top: artistTextItem.bottom
                        }
                        width: parent.width
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        text: {
                            if (infoColumn.isPreparingDownload) {
                                ;("Download Queued")
                            } else {
                                "Downloading " + String(Math.round(infoColumn.downloadProgress * 100)) + "%"
                            }
                        }
                        color: Style.font02Color
                        font: largeFont.font
                        textFormat: Text.PlainText
                    }

                    Rectangle {
                        id: unavailableTrackOverlay
                        anchors.fill: parent
                        parent: row
                        visible: infoColumn.streamingTrackUnavailable || !infoColumn.hasProviderSlot
                        z: 10
                        color: Style.opaqueBase01Color
                        opacity: 0.8

                        Text {
                            anchors {
                                fill: parent
                                margins: 10
                            }
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                            text: infoColumn.streamingTrackUnavailable
                                ? "Track unavailable"
                                : "Simultaneous stream limit reached"
                            color: Style.font02Color
                            font: Style.fontH5
                        }
                    }
                }
            }
        }
    ]

    Rectangle {
        id: progressBar
        objectName: "PlaylistDeck_ProgressBar"
        y: playlistDeckTracklist.rowHeight - progressBar.height
        z: 8
        width: parent.width * percentComplete
        height: 4
        parent: playlistDeckTracklist
        color: Style.active01Color
        opacity: playlistDeckTracklist.rowCount !== 0
        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: 50
            }
        }
    }

    Rectangle {
        id: pausedOverlay
        anchors.fill: parent
        z: 10
        parent: playlistDeckTracklist
        color: Style.opaqueBase01Color
        opacity: playlistDeckTracklist.rowCount == 0 ||
        playlistDeckTracklist.isPlaying ||
        playlistDeckTracklist.hasConnectionError ||
        playlistDeckTracklist.hasStreamingError ||
        playlistDeckTracklist.hasSubscriptionLevelTooLowError
            ? 0
            : 1
        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }
        }

        Text {
            objectName: "PlaylistDeck_Paused_Hint"
            anchors {
                fill: parent
                margins: 10
            }
            visible: pausedOverlay.opacity === 1
            readonly property int playlistDeckIndex: Planck.getProperty("/Client/Librarian/PlaylistDeck/DeckIndex")
                .translator.unnormalized

            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            text: (Math.scI18n ? Math.scI18n.t("Чтобы начать воспроизведение, нажмите PLAY на деке.") : "Чтобы начать воспроизведение, нажмите PLAY на деке.")
            color: Style.fontStaticBrightColor
            font: Style.fontH2
        }
    }

    ErrorOverlay {
        parent: playlistDeckTracklist
        hasError: playlistDeckTracklist.hasConnectionError
        message: (Math.scI18n ? Math.scI18n.t("СВЯЗЬ ПОТЕРЯНА. Подключитесь снова, чтобы продолжить воспроизведение.") : "СВЯЗЬ ПОТЕРЯНА. Подключитесь снова, чтобы продолжить воспроизведение.")
    }

    ErrorOverlay {
        parent: playlistDeckTracklist
        hasError: playlistDeckTracklist.hasSubscriptionLevelTooLowError
        message: (Math.scI18n ? Math.scI18n.t("Недостаточный уровень подписки.") : "Недостаточный уровень подписки.")
    }

    ErrorOverlay {
        parent: playlistDeckTracklist
        hasError: playlistDeckTracklist.hasStreamingError
        message: (Math.scI18n ? Math.scI18n.t("Воспроизведение остановлено после пяти ошибок подряд. Проверьте подключение.") : "Воспроизведение остановлено после пяти ошибок подряд. Проверьте подключение.")
    }

    Text {
        anchors {
            fill: parent
            margins: 10
        }
        parent: playlistDeckTracklist
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        text: (Math.scI18n ? Math.scI18n.t("Выберите Crate или Playlist в режиме просмотра и назначьте выбранный список на Playlist Deck.") : "Выберите Crate или Playlist в режиме просмотра и назначьте выбранный список на Playlist Deck.")
        color: Style.font02Color
        font: Style.fontH2
        visible: parent.rowCount === 0
    }
}
