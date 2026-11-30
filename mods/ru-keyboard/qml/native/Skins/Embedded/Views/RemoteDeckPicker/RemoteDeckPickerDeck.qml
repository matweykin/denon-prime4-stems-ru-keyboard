import QtQuick 2.0
import StateMap 1.0
import airQuick 1.0
import Planck 1.0
import EngineOS.UI.Style 1.0

import Embedded

MouseArea {
    id: entry

    property QObjProperty pSelectionIndex: Planck.getProperty(
        "/Client/Librarian/DevicesController/RemoteDeckPickerSelectionIndex"
    )
    property int selectionIndex: pSelectionIndex && pSelectionIndex.translator
        ? pSelectionIndex.translator.unnormalized
        : 0
    property QObjProperty pSelected: Planck.getProperty("/Client/Librarian/DevicesController/RemoteDeckPickerSelected")
    property bool selected: pSelected && pSelected.translator ? pSelected.translator.state : false
    property QObjProperty pDeckInformation: Planck.getProperty(
        "/Client/Librarian/DevicesController/RemoteDeckPickerInformation"
    )

    property alias playerFont: player.font
    property alias entryFont: entryText.font
    property alias songTitleFont: songTitleText.font

    function triggerSelection() {
        var jsonMessage =
            '{ "uuid": "' + entry.itemData.remoteUuid + '", "deckIndex": ' + entry.itemData.deckIndex + " }"
        pDeckInformation.translator.string = jsonMessage
    }

    onSelectedChanged: {
        if (selectionIndex === globalIndex) {
            triggerSelection()
        }
    }

    property alias showPlayerNumber: player.visible
    property Item itemData

    readonly property bool isCurrent: globalIndex === selectionIndex && selectionIndex !== -1

    visible: itemData ? itemData.isValid : false
    property int globalIndex: -1

    onPressed: forceActiveFocus()
    onClicked: triggerSelection()

    Rectangle {
        id: entryBackground
        anchors.fill: parent
        color: Style.surface01Color

        Behavior on color {
            ColorAnimation {
                duration: 205
            }
        }

        Rectangle {
            color: entry.pressed ? Style.surface04Color : Style.active01Color
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: deckIdentifier.left
            anchors.right: parent.right
            anchors.leftMargin: -29
            anchors.topMargin: showPlayerNumber ? 0 : -4
            visible: entry.isCurrent || entry.pressed
        }

        Text {
            id: player
            anchors {
                left: parent.left
                leftMargin: 38
                verticalCenter: parent.verticalCenter
            }
            elide: Text.ElideMiddle

            color: Style.font02Color
            Behavior on color {
                ColorAnimation {
                    duration: 205
                }
            }

            text: (Math.scI18n ? Math.scI18n.t("ПЛЕЕР %1") : "ПЛЕЕР %1").arg(itemData.playerNumber)
            visible: showPlayerNumber
        }

        Rectangle {
            id: deckIdentifier
            width: 65
            height: 65
            color: "transparent"
            border.color: entry.isCurrent ? Style.surface01Color : itemData.deckColor
            border.width: 3
            radius: 5

            anchors {
                left: player.right
                leftMargin: 50
                verticalCenter: parent.verticalCenter
            }

            Text {
                id: entryText
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    verticalCenter: parent.verticalCenter
                }
                color: parent.border.color

                text: {
                    switch (itemData.deckIndex) {
                        case 1:
                            "A"
                            break
                        case 2:
                            "B"
                            break
                        case 3:
                            "C"
                            break
                        case 4:
                            "D"
                            break
                        default:
                            "?"
                    }
                }
            }
        }

        Item {
            id: keyLabel

            anchors {
                left: deckIdentifier.right
                leftMargin: 10
                verticalCenter: parent.verticalCenter
            }
            width: 130
            height: 100

            property AIRFont keyFont: AIRFont {
                pointSizeF: 33
                family: robotoRegularFontLoader.name
            }

            Text {
                id: keyText
                anchors {
                    centerIn: parent
                    verticalCenterOffset: -2
                }

                text: itemData.songKey
                textFormat: Text.PlainText
                font: parent.keyFont.font
                color: {
                    if (colorizeKey) {
                        root.getColorForKey(text, Style.font01Color)
                    } else if (keyLock) {
                        Style.active01Color
                    } else {
                        Style.font01Color
                    }
                }

                readonly property bool colorizeKey: Planck.getProperty(
                    "/Client/Preferences/Profile/Application/ColorizeKey"
                ).translator.state
            }
        }

        Text {
            id: songTitleText
            anchors {
                left: keyLabel.right
                leftMargin: 0
                verticalCenter: parent.verticalCenter
                right: parent.right
                rightMargin: 38
            }
            elide: Text.ElideMiddle

            color: entry.isCurrent ? Style.surface01Color : Style.font02Color //this seems like a bug
            Behavior on color {
                ColorAnimation {
                    duration: 205
                }
            }

            text: itemData.songTitle
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: deckIdentifier.left
            anchors.right: parent.right
            anchors.leftMargin: -29
            anchors.topMargin: -4
            width: parent.width
            height: 7
            color: Style.surface02Color
            visible: index !== 0 && !entry.showPlayerNumber
        }
    }
}
