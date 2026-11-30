import airQuick 1.0
import EngineOS.UI.Style 1.0
import EngineOS.UI.Controls 1.0
import Planck 1.0
import Qt5Compat.GraphicalEffects
import QtQuick 2.9
import QtQuick.Layouts 1.12
import StateMap 1.0
import UIKit.Icons 1.0
import "Base"
import "img"

OverlayBase {
    id: trackInfo
    objectName: "Browser_TrackList_TrackInfo"

    readonly property AbstractCollectionController currentCollectionController: Planck.librarianController
        .currentCollectionController
    readonly property QAbstractItemModel collectionModel: currentCollectionController
        ? currentCollectionController.collectionModel
        : null
    readonly property var currentCollectionControllerCollectionSelectionIndex: visible && currentCollectionController
        ? currentCollectionController.collectionSelectionModel.currentIndex
        : null
    readonly property bool isPortrait: PlanckGUI.views.isPortrait

    readonly property TrackInfoViewControllerInterface trackData: PlanckGUI.views.trackInfoViewController
    property bool showTrackInfoFromDeck: trackData.infoFromDeck
    property bool showTrackInfoFromList: trackData.infoFromTrackList
    readonly property var currentModelIndex: visible && currentCollectionController
        ? currentCollectionController.collectionSelectionModel.currentIndex
        : null

    pShow: Planck.getProperty("/GUI/ShowTrackInfo")

    property real currentBpm: 0
    property string trackType: " -"
    readonly property bool fileMissing: collectionModel && currentModelIndex
        ? collectionModel.data(currentModelIndex, AbstractCollectionModel.FileMissing) || false
        : false

    function closeOverlay() {
        trackData.handleRatingUpdate()
        if (showTrackInfoFromDeck) {
            trackData.closeTrackInfo()
        }
        hide()
    }

    function updateData() {
        if (showTrackInfoFromDeck) {
            trackData.currentRating = trackData.rawRating
            return
        } else {
            Qt.callLater(trackData.openTrackInfoFromTrackList)
            if (!visible) {
                return
            }
            Qt.callLater(() => {
                trackData.updateRating()
            })
        }
    }

    onCurrentCollectionControllerCollectionSelectionIndexChanged: {
        if (showTrackInfoFromDeck) {
            return
        }
        if (visible) {
            trackData.handleRatingUpdate()
            updateData()
        }
    }

    onVisibleChanged: {
        if (visible) {
            updateData()
        } else {
            if (showTrackInfoFromDeck) {
                trackData.closeTrackInfo()
            }
        }
    }

    Connections {
        target: root
        function onForegroundHasChildrenChanged() {
            if (root.foregroundHasChildren) {
                closeOverlay()
            }
        }
    }

    Connections {
        target: Planck.getProperty("/GUI/ShowBrowseView").translator
        function onStateChanged() {
            closeOverlay()
        }
        enabled: visible
    }

    Connections {
        target: Planck.getProperty("/Client/Librarian/Collections").translator
        function onStateChanged() {
            closeOverlay()
        }
        enabled: visible
    }

    Connections {
        target: root
        function onActiveDecksChanged() {
            closeOverlay()
        }
        enabled: visible
    }

    Connections {
        target: Planck.getProperty("/GUI/CloseDialogs").translator
        function onStateChanged() {
            closeOverlay()
        }
        enabled: visible
    }

    MouseArea {
        anchors.fill: parent

        Rectangle {
            id: backgroundRect
            anchors.fill: parent
            color: Style.surface01Color

            Rectangle {
                id: headerImage
                anchors {
                    left: parent.left
                    right: parent.right
                }
                height: trackInfo.isPortrait ? 409 : 193
                color: Style.surface01Color

                Image {
                    id: headerImg
                    anchors.fill: parent
                    source: trackInfo.isPortrait
                        ? "./img/track_info_header_portrait.png"
                        : "./img/track_info_header_landscape.png"

                    OpacityMask {
                        source: overlay
                        maskSource: headerImg
                    }

                    LinearGradient {
                        id: overlay
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: "transparent"
                            }
                            // Could increase the 1.5 to make the reflection less noticeable
                            GradientStop {
                                position: 1.0
                                color: Style.surface01Color
                            }
                        }
                    }
                }
            }

            DialogCloseButton {
                id: closeButtonPortrait
                objectName: "Dialog_CloseButton_Portrait"
                anchors {
                    right: parent.right
                    top: parent.top
                }
                width: 80
                height: 80
                crossSize: Qt.size(45, 2)
                color: Style.icon02Color
                onClicked: {
                    closeOverlay()
                }
                visible: trackInfo.isPortrait
            }

            Item {
                id: albumArtContainer
                objectName: "TrackInfoAlbumArtContainer"
                anchors {
                    horizontalCenter: trackInfo.isPortrait ? parent.horizontalCenter : undefined
                    left: trackInfo.isPortrait ? undefined : parent.left
                    leftMargin: trackInfo.isPortrait ? undefined : 16
                    top: parent.top
                    topMargin: trackInfo.isPortrait ? 172 : 160
                }
                width: 144
                height: trackInfo.isPortrait ? 30 : 144
                clip: trackInfo.isPortrait

                Image {
                    id: albumArtReflection
                    anchors {
                        top: trackInfo.isPortrait ? parent.top : undefined
                        left: trackInfo.isPortrait ? parent.left : undefined
                        right: trackInfo.isPortrait ? parent.right : undefined
                        fill: !trackInfo.isPortrait ? parent : undefined
                        centerIn: !trackInfo.isPortrait ? parent : undefined
                    }
                    height: trackInfo.isPortrait ? 144 : undefined
                    fillMode: Image.PreserveAspectCrop
                    source: trackData.albumArt

                    transform: [
                        // Translating Y by the width and mirroring the image
                        Matrix4x4 {
                            matrix: Qt.matrix4x4(1, 0, 0, 0, 0, -1, 0, albumArtReflection.width, 0, 0, 1, 0, 0, 0, 0, 1)
                        }
                    ]

                    OpacityMask {
                        source: mask
                        maskSource: albumArtReflection
                    }

                    LinearGradient {
                        id: mask
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop {
                                position: 0.75
                                color: Style.surface01Color
                            }
                            // Could increase the 1.5 to make the reflection less noticeable
                            GradientStop {
                                position: 1.5
                                color: "transparent"
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 10

                Item {
                    Layout.fillWidth: true
                    height: trackInfo.isPortrait ? 17 : 6
                }

                Rectangle {
                    id: topHeader
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredHeight: trackInfo.isPortrait ? 350 : 144
                    Layout.preferredWidth: parent.width - 32
                    color: "transparent"

                    Image {
                        id: albumArt
                        anchors {
                            top: trackInfo.isPortrait ? parent.top : undefined
                            horizontalCenter: trackInfo.isPortrait ? parent.horizontalCenter : undefined
                            left: !trackInfo.isPortrait ? parent.left : undefined
                        }
                        width: 144
                        height: 144
                        source: trackData.albumArt
                    }

                    ScrollableText {
                        id: trackTitle
                        objectName: "TrackInfo_Title"
                        anchors {
                            left: trackInfo.isPortrait ? undefined : albumArt.right
                            leftMargin: trackInfo.isPortrait ? undefined : 16
                            bottom: trackInfo.isPortrait ? parent.bottom : trackArtist.top
                            bottomMargin: trackInfo.isPortrait ? 138 : 8
                        }
                        width: trackInfo.isPortrait ? parent.width : 692
                        height: 50
                        color: Style.icon02Color
                        font: Style.fontDisplay
                        scroll: true
                        text: trackData.song || "-"
                        horizontalAlignment: trackInfo.isPortrait ? Text.AlignHCenter : Text.AlignLeft
                    }

                    ScrollableText {
                        id: trackArtist
                        objectName: "TrackInfo_Artist"
                        anchors {
                            left: trackInfo.isPortrait ? undefined : albumArt.right
                            leftMargin: trackInfo.isPortrait ? undefined : 16
                            bottom: parent.bottom
                            bottomMargin: trackInfo.isPortrait ? 96 : undefined
                        }
                        width: trackInfo.isPortrait ? parent.width : 692
                        height: 30
                        color: Style.icon01Color
                        font: Style.fontH0
                        scroll: true
                        text: trackData.artist || "-"
                        horizontalAlignment: trackInfo.isPortrait ? Text.AlignHCenter : Text.AlignLeft
                    }

                    DialogCloseButton {
                        id: closeButtonLandscape
                        objectName: "Dialog_CloseButton_Landscape"
                        anchors {
                            right: parent.right
                            top: parent.top
                        }
                        width: 80
                        height: 80
                        crossSize: Qt.size(45, 2)
                        color: Style.icon02Color
                        onClicked: {
                            closeOverlay()
                        }
                        visible: !trackInfo.isPortrait
                    }

                    Rectangle {
                        id: trackFooter
                        anchors {
                            bottom: parent.bottom
                            horizontalCenter: trackInfo.isPortrait ? parent.horizontalCenter : undefined
                            right: !trackInfo.isPortrait ? parent.right : undefined
                        }
                        height: trackInfo.isPortrait ? 56 : 32
                        width: trackInfo.isPortrait ? 362 : 303
                        color: "transparent"

                        Text {
                            objectName: "TrackInfo_Length"
                            anchors {
                                right: trackFooterDivider.left
                                rightMargin: getRightMargin(trackData.formatTimeString(trackData.length || "     -"))
                                bottom: trackInfo.isPortrait ? parent.bottom : undefined
                                bottomMargin: trackInfo.isPortrait ? 16.5 : undefined
                                top: !trackInfo.isPortrait ? parent.top : undefined
                            }
                            height: trackInfo.isPortrait ? 23 : 19
                            width: trackInfo.isPortrait ? 90 : 52
                            property string timeString: trackData.length || "     -"

                            function getRightMargin(timeString) {
                                if (timeString.split(":").length - 1 === 2) {
                                    return trackInfo.isPortrait ? 62 : 160
                                } else if (timeString.length === 5 && !timeString.includes("-")) {
                                    return trackInfo.isPortrait ? 35 : 145
                                }
                                return trackInfo.isPortrait ? 20 : 130
                            }
                            text: trackData.formatTimeString(timeString) || "     -"
                            font: trackInfo.isPortrait
                                ? Style.makeFont(Style.fontDisplay.family, 32, Font.Normal)
                                : Style.fontH0
                            color: Style.icon02Color
                            verticalAlignment: trackInfo.isPortrait ? Text.AlignVCenter : Qt.AlignTop
                        }

                        Rectangle {
                            id: trackFooterDivider
                            anchors {
                                left: trackInfo.isPortrait ? parent.left : undefined
                                leftMargin: trackInfo.isPortrait ? 120.75 : undefined
                                right: !trackInfo.isPortrait ? parent.right : undefined
                                rightMargin: !trackInfo.isPortrait ? 123 : undefined
                                verticalCenter: parent.verticalCenter
                            }
                            height: 32
                            width: 1
                            color: Style.surface03Color
                        }

                        Text {
                            objectName: "TrackInfo_Key"
                            anchors {
                                left: parent.left
                                leftMargin: trackInfo.isPortrait ? 290 : 84
                                bottom: trackInfo.isPortrait ? parent.bottom : undefined
                                bottomMargin: trackInfo.isPortrait ? 16.5 : undefined
                                top: !trackInfo.isPortrait ? parent.top : undefined
                            }
                            height: trackInfo.isPortrait ? 23 : 19
                            width: trackInfo.isPortrait ? 90 : 96
                            text: trackData.key || "-"

                            font: trackInfo.isPortrait
                                ? Style.makeFont(Style.fontDisplay.family, 32, Font.Normal)
                                : Style.fontH0
                            color: root.getColorForKey(text, Style.icon02Color)
                            verticalAlignment: trackInfo.isPortrait ? Text.AlignVCenter : Qt.AlignTop
                            horizontalAlignment: trackInfo.isPortrait ? Text.AlignLeft : Text.AlignHCenter
                        }

                        Rectangle {
                            anchors {
                                right: parent.right
                                rightMargin: trackInfo.isPortrait ? 120.75 : 219
                                verticalCenter: parent.verticalCenter
                            }
                            height: 32
                            width: 1
                            color: Style.surface03Color
                        }

                        function checkDigitCount(number) {
                            if (number >= 100 && number <= 999) {
                                return 3
                            } else if (number >= 10 && number <= 99) {
                                return 2
                            } else {
                                return 0
                            }
                        }
                        property real digitCount: trackData.getDigitCount(trackData.bpm)

                        Text {
                            id: bpmText
                            objectName: "TrackInfo_BPM"
                            anchors {
                                left: parent.left
                                leftMargin: trackInfo.isPortrait ? (trackFooter.digitCount === 3 ? 146.5 : 156.5) : 212
                                bottom: parent.bottom
                                bottomMargin: trackInfo.isPortrait ? 14 : 10
                            }
                            height: trackInfo.isPortrait ? 28 : 29
                            width: trackInfo.isPortrait ? 89 : 91
                            text: trackData.bpm === 0 ? (trackInfo.isPortrait ? "   -" : " -") : trackData.bpm
                            font: trackInfo.isPortrait
                                ? Style.fontDisplay
                                : Style.makeFont(Style.fontDisplay.family, 36, Font.Normal)
                            color: Style.icon02Color
                            verticalAlignment: trackInfo.isPortrait ? Text.AlignVCenter : Qt.AlignTop
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    height: 12
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: parent.width - 32
                    Layout.preferredHeight: 1
                    color: Style.surface03Color
                }

                Item {
                    Layout.fillWidth: true
                    height: 11
                }

                Rectangle {
                    id: contentContainer
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: trackInfo.isPortrait ? 768 : parent.width - 32
                    Layout.preferredHeight: trackInfo.isPortrait ? 168 : 68

                    color: "transparent"

                    Text {
                        id: album
                        anchors {
                            left: parent.left
                            top: parent.top
                        }
                        width: 76
                        height: 11
                        text: (Math.scI18n ? Math.scI18n.t("Альбом") : "Альбом")
                        font: Style.fontH4
                        color: Style.icon01Color
                    }

                    Text {
                        objectName: "TrackInfo_Album"
                        anchors {
                            left: album.right
                            bottom: album.bottom
                        }
                        height: 18
                        width: 332
                        text: trackData.album || " -"
                        font: Style.fontH0
                        color: Style.icon02Color
                        elide: Text.ElideRight
                    }

                    Text {
                        id: genre
                        anchors {
                            left: parent.left
                            top: parent.top
                            topMargin: 50
                        }
                        width: 76
                        height: 11
                        text: (Math.scI18n ? Math.scI18n.t("Жанр") : "Жанр")
                        font: Style.fontH4
                        color: Style.icon01Color
                    }

                    Text {
                        objectName: "TrackInfo_Genre"
                        anchors {
                            left: genre.right
                            bottom: genre.bottom
                        }
                        height: 18
                        width: 332
                        text: trackData.genre || " -"
                        font: Style.fontH0
                        color: Style.icon02Color
                        elide: Text.ElideRight
                    }

                    Text {
                        id: label
                        anchors {
                            left: parent.left
                            leftMargin: trackInfo.isPortrait ? 0 : 16 + 456.5
                            top: parent.top
                            topMargin: trackInfo.isPortrait ? 100 : 0
                        }
                        width: 76
                        height: 11
                        text: (Math.scI18n ? Math.scI18n.t("Подпись") : "Подпись")
                        font: Style.fontH4
                        color: Style.icon01Color
                    }

                    Text {
                        objectName: "TrackInfo_Label"
                        anchors {
                            left: label.right
                            bottom: label.bottom
                        }
                        height: 18
                        width: 332
                        text: trackData.label || " -"
                        font: Style.fontH0
                        color: Style.icon02Color
                        elide: Text.ElideRight
                    }

                    Text {
                        id: trackSource
                        anchors {
                            left: parent.left
                            leftMargin: trackInfo.isPortrait ? 0 : 16 + 456.5
                            top: parent.top
                            topMargin: trackInfo.isPortrait ? 150 : 50
                        }
                        width: 76
                        height: 11
                        text: (Math.scI18n ? Math.scI18n.t("Источник") : "Источник")
                        font: Style.fontH4
                        color: Style.icon01Color
                    }

                    Text {
                        objectName: "TrackInfo_Source"
                        anchors {
                            left: trackSource.right
                            bottom: trackSource.bottom
                        }
                        height: 18
                        width: 332
                        text: (typeof root !== "undefined" && root && root.scBrand ? root.scBrand(trackData.streamingSource, trackData.infoFromDeck ? trackData.deckIndex : 0) : trackData.streamingSource) || "Local Drive"
                        font: Style.fontH0
                        color: Style.icon02Color
                        elide: Text.ElideRight
                    }

                    Text {
                        id: release
                        anchors {
                            left: parent.left
                            leftMargin: trackInfo.isPortrait ? 16 + 456.5 : (16 + 456.5) * 2
                            top: parent.top
                            topMargin: trackInfo.isPortrait ? 100 : 0
                        }
                        width: 76
                        height: 11
                        text: (Math.scI18n ? Math.scI18n.t("Отпустить") : "Отпустить")
                        font: Style.fontH4
                        color: Style.icon01Color
                    }

                    Text {
                        objectName: "TrackInfo_Release"
                        anchors {
                            left: release.right
                            bottom: release.bottom
                        }
                        height: 18
                        width: 332
                        text: trackData.year || " -"
                        font: Style.fontH0
                        color: Style.icon02Color
                        elide: Text.ElideRight
                    }

                    Text {
                        id: fileType
                        anchors {
                            left: parent.left
                            leftMargin: trackInfo.isPortrait ? 16 + 456.5 : (16 + 456.5) * 2
                            top: parent.top
                            topMargin: trackInfo.isPortrait ? 150 : 50
                        }
                        width: 76
                        height: 11
                        text: (Math.scI18n ? Math.scI18n.t("Тип файла") : "Тип файла")
                        font: Style.fontH4
                        color: Style.icon01Color
                    }

                    Text {
                        objectName: "TrackInfo_FileType"
                        anchors {
                            left: fileType.right
                            bottom: fileType.bottom
                        }
                        height: 18
                        width: 332

                        text: trackData.trackType
                        font: Style.fontH0
                        color: Style.icon02Color
                        elide: Text.ElideRight
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 11
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: parent.width - 32
                    Layout.preferredHeight: 1
                    color: Style.surface03Color
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 11
                }

                Rectangle {
                    id: comment
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredHeight: trackInfo.isPortrait ? 75 : 45
                    Layout.preferredWidth: parent.width - 32
                    color: Style.surface01Color

                    Text {
                        id: commentLabel
                        anchors {
                            left: parent.left
                            bottom: parent.bottom
                            bottomMargin: trackInfo.isPortrait ? 69 : 38
                        }
                        width: 76
                        height: 11
                        text: (Math.scI18n ? Math.scI18n.t("Комментарий") : "Комментарий")
                        font: Style.fontH4
                        color: Style.icon01Color
                    }

                    Text {
                        objectName: "TrackInfo_Comment"
                        anchors {
                            left: parent.left
                            top: parent.top
                            topMargin: 18
                        }
                        height: trackInfo.isPortrait ? 48 : 18
                        width: parent.width - 32
                        text: trackData.comment || " -"
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        font: Style.fontH0
                        color: Style.icon02Color
                        elide: Text.ElideRight
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: trackInfo.isPortrait ? 380 : 248
                }

                Rectangle {
                    id: divider
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: parent.width - 32
                    Layout.preferredHeight: 1
                    color: Style.surface03Color
                }

                Rectangle {
                    id: bottomContent
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillHeight: true
                    Layout.fillWidth: !trackInfo.isPortrait
                    Layout.preferredWidth: trackInfo.isPortrait ? 800 : implicitWidth
                    color: Style.surface01Color
                    layer.enabled: true
                    layer.smooth: true

                    Rectangle {
                        id: ratingBorder
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                            leftMargin: !trackInfo.isPortrait ? 10 : 0
                        }
                        width: trackInfo.isPortrait ? parent.width / 2 + 35 : parent.width / 3
                        height: parent.height
                        color: "transparent"

                        MouseArea {
                            id: rating
                            anchors.fill: parent

                            // A track with no row in a librarian database - one a
                            // browser hydrated for a deck load, such as OneLibrary's -
                            // has nowhere to store a rating, so the stars only report
                            // what the deck read from that library.
                            enabled: trackData.ratingEditable

                            function isTrackInDatabase() {
                                if (!visible || !collectionModel || !currentModelIndex) {
                                    return false
                                }

                                let path = collectionModel.data(currentModelIndex, AbstractCollectionModel.AbsolutePath)
                                if (!path) {
                                    return false
                                }

                                return trackData.isTrackInDatabase()
                            }

                            onVisibleChanged: {
                                if (visible && trackData.ratingEditable) {
                                    trackData.updateRating()
                                }
                            }

                            onPressed: mouse => {
                                if (trackInfo.fileMissing && isTrackInDatabase()) {
                                    return
                                }
                                trackData.previousRating = trackData.currentRating
                                mouse.accepted = true
                                forceActiveFocus()
                                setRatingFromMouse(mouseX, mouseY)
                            }

                            onPositionChanged: mouse => {
                                if (trackInfo.fileMissing && isTrackInDatabase()) {
                                    return
                                }
                                mouse.accepted = true
                                setRatingFromMouse(mouseX, mouseY)
                            }

                            function setRatingFromMouse(mouseX, mouseY) {
                                const baseOffset = trackInfo.isPortrait ? 95 : 90.333
                                const sectionWidth = 82

                                if (mouseX > width || mouseY < 0 || mouseY > height) {
                                    trackData.currentRating = trackData.previousRating
                                } else {
                                    if (mouseX <= 25) {
                                        trackData.currentRating = 0
                                    } else if (mouseX <= baseOffset) {
                                        trackData.currentRating = 20
                                    } else if (mouseX <= baseOffset + sectionWidth) {
                                        trackData.currentRating = 40
                                    } else if (mouseX <= baseOffset + sectionWidth * 2) {
                                        trackData.currentRating = 60
                                    } else if (mouseX <= baseOffset + sectionWidth * 3) {
                                        trackData.currentRating = 80
                                    } else {
                                        trackData.currentRating = 100
                                    }
                                }
                                trackData.setLastSelectedIndex(trackInfo.currentModelIndex)
                                trackData.ratingUpdated = true
                                trackData.ratingToStore = trackData.currentRating
                            }

                            RowLayout {
                                id: ratingRow
                                anchors.centerIn: parent
                                spacing: 31

                                Repeater {
                                    model: 5
                                    QuickStar {
                                        objectName: "TrackInfo_RatingStar"
                                        Layout.preferredWidth: 51
                                        Layout.preferredHeight: 51
                                        required property int index
                                        color: trackData.currentRating >= 20 * (index + 1)
                                            ? Style.icon01Color
                                            : Style.alpha(Style.icon02Color, 0.2)
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                }
            }
        }
    }
}
