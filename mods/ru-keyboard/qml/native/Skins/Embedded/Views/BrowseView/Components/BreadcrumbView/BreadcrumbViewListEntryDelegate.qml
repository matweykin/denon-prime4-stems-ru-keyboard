import QtQuick 2.0
import Planck 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0
import UIKit.Icons 1.0 as Icons
import UIKit.Elements 1.0
import "../../../../Items"

AIRTouchListDelegate {
    id: delegate
    onClicked: mouse => {
        forceActiveFocus()
        if (arrow.visible) {
            // Not using a MouseArea to not mess with AIRTouchList's touch handling.
            var arrowPos = arrow.mapFromItem(delegate, mouse.x, mouse.y)
            if (arrow.contains(arrowPos)) {
                push()
            }
        }
    }

    readonly property bool isCurrent: isCurrentRow

    readonly property int rowIndex: delegate.index

    property bool hasChildren: false
    readonly property bool isFetching: childModel && childModel.isFetching
    property bool isSmartlist: false
    property bool isStemslist: false
    property bool isTidalOfflinePlaylist: false
    property int bankTag: 0
    property string iconImage: ""
    property bool iconAdjustsForDayMode: false

    property var childModel
    property real spinnerRotation: 0

    property bool isInFocus: false
    property bool isDragged: false
    property int specialFlags: 0
    property string subText: ""
    property alias titleFont: titleScrollableText.font
    property alias title: titleScrollableText.text
    property alias background: backgroundRect

    property bool animateBackground: true

    property bool isCurrentTrackCollection: false

    signal push()

    onSubTextChanged: {
        subTextScrollableText.text = subText
    }

    acceptedDropType: {
        var result = AIRTouchEnums.None
        if (!isDragged && passingDragInfo.matchingKeys) {
            passingDragInfo.matchingKeys.forEach(function (key) {
                if (key === TouchDragReorderLists) {
                    result |= AIRTouchEnums.Above | AIRTouchEnums.Below
                } else if (key === TouchDragTracksToList ||
                    key === TouchDragListToList ||
                    key === TouchDragListToStemsList ||
                    key === TouchDragTracksToStemsList) {
                    result |= AIRTouchEnums.Inside
                }
            })
        }
        return result
    }

    color: Style.surface01Color

    opacity: isDragged ? 0.3 : 1
    Behavior on opacity {
        NumberAnimation {
            duration: 300
        }
    }
    Item {
        visible: delegate.specialFlags && delegate.specialFlags & SpecialCategoryFlags.Fetching
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.margins: 10
        Text {
            anchors {
                horizontalCenter: parent.horizontalCenter
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: -20
            }
            wrapMode: Text.NoWrap
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: (Math.scI18n ? Math.scI18n.t("Загрузка дополнительных данных…") : "Загрузка дополнительных данных…")
            font: fetchingFont.font
            color: Style.font02Color

            AIRFont {
                id: fetchingFont
                family: root.robotoLightFontLoader.name
                pointSizeF: 15
            }
        }
        Spinner {
            anchors {
                horizontalCenter: parent.horizontalCenter
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: 20
            }
            width: 40
            height: 40
            running: true
            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                }
            }
        }
    }
    Item {
        visible: !delegate.specialFlags || delegate.specialFlags & (SpecialCategoryFlags.Fetching === 0)
        anchors {
            fill: parent
        }
        Rectangle {
            id: backgroundRect
            anchors {
                topMargin: 0
                fill: parent
            }
            border.color: delegate.isInFocus ? Style.focus02Color : Style.focus01Color
            Behavior on border.color {
                enabled: delegate.animateBackground
                ColorAnimation {
                    duration: Style.animationDuration
                }
            }
            border.width: delegate.isCurrentRow ? 2 : 0
            color: {
                if (isCurrentTrackCollection) {
                    if (delegate.isInFocus) {
                        Style.focus02Color
                    } else {
                        Style.focus01Color
                    }
                } else {
                    Style.surface01Color
                }
            }
            Behavior on color {
                enabled: delegate.animateBackground
                ColorAnimation {
                    duration: Style.animationDuration
                }
            }
        }

        BankTag {
            id: breadcrumbTag
            index: delegate.bankTag

            anchors {
                leftMargin: 17
                verticalCenter: parent.verticalCenter
                left: parent.left
            }
            inFocus: isCurrent
            width: 32
            visible: delegate.bankTag > 0
        }

        Icons.ColoredImage {
            id: breadcrumbIconImage
            anchors {
                leftMargin: 17
                verticalCenter: parent.verticalCenter
                left: parent.left
            }
            width: 22
            height: 22
            source: delegate.iconImage
            visible: delegate.iconImage
            color: delegate.isCurrentRow ? Style.icon02Color : Style.font01Color
            useOriginal: !delegate.iconAdjustsForDayMode
        }

        Column {
            id: textColumn
            property alias textContentWidth: titleScrollableText.contentWidth

            anchors {
                left: delegate.bankTag > 0 || delegate.iconImage ? breadcrumbTag.right : parent.left
                right: arrow.visible ? arrow.left : parent.right
                margins: delegate.bankTag > 0 || delegate.iconImage ? 12 : 24
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: subTextScrollableText.text ? Math.abs(spacing) / 2 : 0
            }
            spacing: -8

            ScrollableText {
                id: titleScrollableText
                objectName: "BreadcrumbViewDelegateScrollableTitle"

                anchors {
                    left: parent.left
                    right: parent.right
                }
                height: delegate.height / 2 + 2

                color: delegate.isCurrentRow ? Style.font02Color : Style.font01Color
                scroll: delegate.isCurrentRow && delegate.isInFocus
            }

            AIRFont {
                id: subTextFont
                pointSizeF: 12
                family: root.robotoRegularFontLoader.name
            }

            ScrollableText {
                id: subTextScrollableText
                visible: text !== ""
                anchors {
                    left: parent.left
                    right: parent.right
                }
                height: delegate.height / 2 + 2
                font: subTextFont.font
                text: ""
                color: Style.font02Color
                scroll: delegate.isCurrentRow && delegate.isInFocus
            }
        }

        Icons.ColoredImage {
            objectName: "TidalIcon"
            anchors {
                verticalCenter: parent.verticalCenter
                left: textColumn.left
                leftMargin: textColumn.textContentWidth + 12
            }
            width: 30
            height: 30
            source: "qrc:/Skins/UIKit/Icons/SourceTIDAL.png"
            color: delegate.isCurrentRow ? Style.icon02Color : Style.font01Color
            visible: !delegate.isFetching && delegate.isTidalOfflinePlaylist
        }

        Item {
            id: arrow

            anchors {
                top: parent.top
                bottom: parent.bottom
                right: parent.right
            }

            width: 80
            visible: delegate.hasChildren || delegate.isFetching || delegate.isSmartlist || delegate.isStemslist

            Icons.ColoredImage {
                objectName: "arrow"
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -2
                source: Qt.resolvedUrl("img/arrow.png")
                rotation: 180
                color: delegate.isCurrentRow ? Style.icon02Color : Style.font01Color

                visible: !spinner.visible && delegate.hasChildren

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
            }

            Spinner {
                id: spinner
                anchors.centerIn: parent
                width: 32
                height: 32
                visible: delegate.isFetching
                rotation: delegate.isFetching ? delegate.spinnerRotation : 0
                spinnerAnimation: null
            }

            Icons.ColoredImage {
                objectName: "SmartlistCog"
                anchors.centerIn: parent
                source: Qt.resolvedUrl("img/settings.png")
                color: delegate.isCurrentRow ? Style.icon02Color : Style.font01Color
                visible: !delegate.isFetching && delegate.isSmartlist

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
            }

            Icons.ColoredImage {
                objectName: "StemsIcon"
                id: stemsIcon
                anchors.centerIn: parent
                source: "qrc:/Skins/UIKit/Icons/Stems30x30.png"
                color: delegate.isCurrentRow ? Style.icon02Color : Style.font01Color
                visible: !delegate.isFetching && delegate.isStemslist

                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }

                PulseAnimation {
                    id: pulseAnimation

                    readonly property StemsQueueManager manager: Planck.librarianController.stemsQueueManager || null
                    running: manager && manager.totalRenderStemsQueueCount > 0
                    target: stemsIcon
                    property: "opacity"
                }
            }
        }
    }
}
