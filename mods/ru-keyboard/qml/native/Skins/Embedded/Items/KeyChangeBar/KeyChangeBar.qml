import QtQuick 2.0
import airQuick 1.0
import StateMap 1.0

import EngineOS.UI.Style 1.0
import "../"
import "Components"

Rectangle {
    id: keyChangeBar
    width: 100
    height: 20
    color: Style.surface02Color

    property int horizontalCenterOffset: 0

    property int deckIndex
    onDeckIndexChanged: close()

    property bool deckLoaded: false

    property real controlScale: 1
    property real alterationButtonMargin: 30
    property real doneButtonMargin: 22

    property alias keyOffsetFont: keyValue.keyOffsetFont
    property alias keyOffsetSpacing: keyValue.spacing

    readonly property QObjProperty pShowKeyChangeBar: Planck.getProperty("/GUI/ShowKeyChangeBar%1".arg(deckIndex))
    visible: pShowKeyChangeBar.translator && pShowKeyChangeBar.translator.state

    readonly property QObjProperty pKeyLockActive: Planck.getProperty(
        "/Engine/Deck%1/Track/KeyLock".arg(keyChangeBar.deckIndex)
    )
    readonly property bool keyLockActive: pKeyLockActive.translator && pKeyLockActive.translator.state

    readonly property QObjProperty pLine: Planck.getProperty("/Engine/Mixer/Channel%1/Line".arg(deckIndex))
    readonly property bool line: pLine.translator && pLine.translator.state

    QmlPropertyObserver {
        stateMap: Planck.stateMap()
        onPropertyStateChanged: keyChangeBar.close()
        enabled: keyChangeBar.pShowKeyChangeBar.translator && keyChangeBar.pShowKeyChangeBar.translator.state
        paths: [
            "/Engine/Deck%1/LoadToDeck".arg(keyChangeBar.deckIndex),
            "/Engine/Deck%1/Track/Unload".arg(keyChangeBar.deckIndex),
            "/Engine/Deck%1/Track/KeyLock".arg(keyChangeBar.deckIndex),
            "/Engine/Mixer/Channel%1/Line".arg(keyChangeBar.deckIndex),
            "/GUI/ShowBrowseView",
        ]
    }

    function close() {
        if (pShowKeyChangeBar && pShowKeyChangeBar.translator && pShowKeyChangeBar.translator.state) {
            pShowKeyChangeBar.translator.state = false
        }
    }

    QmlPropertyFilter {
        filterProperty: keyChangeBar.pShowKeyChangeBar
        active: Planck.getProperty("/GUI/ShowBrowseView").translator.state ||
            !keyChangeBar.deckLoaded ||
            !keyLockActive ||
            line
    }

    KeyAlterationButton {
        id: decrementKey

        readonly property QObjProperty pPreviousKey: Planck.getProperty(
            "/Engine/Deck%1/Track/PrevKey".arg(keyChangeBar.deckIndex)
        )

        anchors {
            right: keyValueBackground.left
            rightMargin: parent.alterationButtonMargin
            verticalCenter: keyValueBackground.verticalCenter
        }
        scale: parent.controlScale
        text: pPreviousKey.translator ? pPreviousKey.translator.string : ""
        prop: Planck.getProperty("/Engine/Deck%1/Track/DecrementKey".arg(keyChangeBar.deckIndex))
        buttonLayerComponent: Rectangle {
            radius: incrementKey.radius
            antialiasing: true
            color: parent.parent.pressed ? Style.icon01Color : Style.surface02Color
            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 32
                height: 3
                color: parent.parent.parent.pressed ? Style.surface01Color : Style.icon01Color
                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
                radius: 2
                antialiasing: true
            }
        }
    }

    Item {
        id: keyValueBackground
        anchors {
            centerIn: parent
            horizontalCenterOffset: parent.horizontalCenterOffset
        }
        width: 200
        height: 80
        scale: parent.controlScale

        KeyInfo {
            id: keyValue
            anchors.horizontalCenter: parent.horizontalCenter
            y: 7
            width: 98
            keyFont.pointSizeF: 33
            keyOffsetFont.pointSizeF: 19
            keyCentsVisible: false
            keyOffsetVisible: true
            deckIndex: keyChangeBar.deckIndex
            deckLoaded: keyChangeBar.deckLoaded
            property var deckview: PlanckGUI.views.performanceViewController.deckController.deckViews[
                keyChangeBar.deckIndex - 1
            ]
            keyEditorController: deckview && deckview.keyEditor
        }
    }

    KeyAlterationButton {
        id: incrementKey

        readonly property QObjProperty pNextKey: Planck.getProperty(
            "/Engine/Deck%1/Track/NextKey".arg(keyChangeBar.deckIndex)
        )

        anchors {
            left: keyValueBackground.right
            leftMargin: parent.alterationButtonMargin
            verticalCenter: keyValueBackground.verticalCenter
        }
        scale: parent.controlScale
        text: pNextKey.translator ? pNextKey.translator.string : ""
        mirrorLayout: true
        prop: Planck.getProperty("/Engine/Deck%1/Track/IncrementKey".arg(keyChangeBar.deckIndex))
        buttonLayerComponent: Rectangle {
            radius: incrementKey.radius
            antialiasing: true
            color: parent.parent.pressed ? Style.active01Color : Style.surface02Color
            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 32
                height: 3
                color: parent.parent.parent.pressed ? Style.surface01Color : Style.icon01Color
                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
                radius: 2
                antialiasing: true
            }

            Rectangle {
                anchors.centerIn: parent
                width: 3
                height: 32
                color: parent.parent.parent.pressed ? Style.surface01Color : Style.icon01Color
                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
                radius: 2
                antialiasing: true
            }
        }
    }

    AIRToggleButton {
        anchors {
            right: parent.right
            rightMargin: parent.doneButtonMargin
            verticalCenter: keyValueBackground.verticalCenter
        }
        width: 200
        height: 80
        scale: parent.controlScale
        prop: keyChangeBar.pShowKeyChangeBar

        Rectangle {
            anchors.fill: parent
            antialiasing: true
            radius: 7
            color: "transparent"

            border.width: 3
            border.color: parent.pressed ? Style.active01Color : Style.icon01Color
            Behavior on border.color {
                ColorAnimation {
                    duration: 150
                }
            }
        }

        Text {
            id: textItem
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            font: labelFont.font
            text: (Math.scI18n ? Math.scI18n.t("ГОТОВО") : "ГОТОВО")
            color: parent.pressed ? Style.active01Color : Style.font01Color
            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            AIRFont {
                id: labelFont
                pointSizeF: 20
                family: root.robotoMediumFontLoader.name
            }
        }
    }
}
