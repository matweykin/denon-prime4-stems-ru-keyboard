import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

import EngineOS.UI.Style
import EngineOS.UI.Controls
import Planck
import StateMap
import UIKit.Icons
import UIKit.Elements
import UIKit.Style

Dialog {
    id: padModeSelect
    objectName: `PadModeSelectDialogue${deckIndex}`

    required property int deckIndex
    required property PadViewDeckModeSelectInterface padViewDeckModeSelect
    visible: padViewDeckModeSelect.visible

    Connections {
        target: padModeSelect
        function onVisibleChanged() {
            if (visible) {
                timer.restart()
            } else {
                timer.stop()
            }
        }
    }

    Connections {
        target: padModeSelect.padViewDeckModeSelect
        enabled: padModeSelect.padViewDeckModeSelect.visible
        function onPadViewModeChanged() {
            padModeSelect.padViewDeckModeSelect.hide()
        }
    }

    Connections {
        target: root
        enabled: padModeSelect.padViewDeckModeSelect.visible
        function onCurrentOverlayChanged() {
            padModeSelect.padViewDeckModeSelect.hide()
        }
    }

    Connections {
        target: root.foreground
        enabled: padModeSelect.padViewDeckModeSelect.visible
        function onChildrenChanged() {
            padModeSelect.padViewDeckModeSelect.hide()
        }
    }

    Connections {
        target: Planck.getProperty("/GUI/CloseDialogs").translator
        enabled: padModeSelect.padViewDeckModeSelect.visible
        function onStateChanged() {
            padModeSelect.padViewDeckModeSelect.hide()
        }
    }

    Connections {
        target: Planck.getProperty("/Qml/CloseCurrentDialog").translator
        enabled: padModeSelect.padViewDeckModeSelect.visible
        function onStateChanged() {
            padModeSelect.padViewDeckModeSelect.hide()
        }
    }

    Connections {
        target: Planck.getProperty("/GUI/ShowBrowseView").translator
        enabled: padModeSelect.padViewDeckModeSelect.visible
        function onStateChanged() {
            padModeSelect.padViewDeckModeSelect.hide()
        }
    }

    Timer {
        id: timer
        interval: 15000
        running: false
        repeat: false
        onTriggered: padModeSelect.padViewDeckModeSelect.hide()
    }

    parent: root
    width: (typeof root !== "undefined" && root && root.transformed ? root.transformed.width : planckQuickView.defaultScreenSize.width)
    height: (typeof root !== "undefined" && root && root.transformed ? root.transformed.height : planckQuickView.defaultScreenSize.height)
    anchors.centerIn: root
    topPadding: 32
    leftPadding: 0
    rightPadding: 0
    bottomPadding: 0
    modal: true
    dim: false
    onVisibleChanged: {
        if (visible) {
            forceActiveFocus()
        }
    }
    enter: Transition {
        NumberAnimation {
            property: "opacity"
            to: 1.0
            duration: 150
        }
    }
    exit: Transition {
        NumberAnimation {
            property: "opacity"
            to: 0.0
            duration: 150
        }
    }

    background: Rectangle {
        color: Style.surface01Color
    }

    header: Item {
        width: parent.width
        height: 80

        TapHandler {
            // Qt bug, TapHandler on background should be enough
            onTapped: padModeSelect.padViewDeckModeSelect.hide()
        }

        Row {
            x: 19
            anchors.verticalCenter: parent.verticalCenter
            spacing: 16

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (Math.scI18n ? Math.scI18n.t("Пэды исполнения") : "Пэды исполнения")
                font: Style.mainFont(32)
                color: Style.font02Color
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: 32
                color: Style.surface03Color
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: `Дека ${padModeSelect.deckIndex}`
                font: Style.mainFont(22)
                color: Style.font01Color
            }
        }

        ColoredImage {
            anchors {
                verticalCenter: parent.verticalCenter
                right: parent.right
                rightMargin: 12
            }
            source: Qt.resolvedUrl("img/icon_close_dialog.png")
            color: Style.icon02Color
        }
    }

    contentItem: Item {
        width: parent.width
        height: padModeSelect.height - header.height - footer.height
        clip: padsListView.interactive

        TapHandler {
            // Qt bug, TapHandler on background should be enough
            onTapped: padModeSelect.padViewDeckModeSelect.hide()
        }

        ListView {
            id: padsListView
            anchors.fill: parent
            interactive: contentHeight > height
            model: padModeSelect.padViewDeckModeSelect.padModeSections

            readonly property int padColumns: 5
            readonly property int sideMargin: PlanckGUI.views.isAspect16x9 ? 139 : 96
            readonly property int padSpacing: 8
            readonly property real rowWidth: width - sideMargin * 2
            readonly property real padWidth: (rowWidth - (padColumns - 1) * padSpacing) / padColumns
            readonly property real padHeight: 80

            delegate: ColumnLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                width: padsListView.rowWidth
                visible: padRepeater.count > 0
                spacing: 0
                Row {
                    Layout.fillWidth: true
                    Layout.minimumHeight: 24
                    Layout.maximumHeight: 24
                    spacing: 4
                    ColoredImage {
                        anchors.verticalCenter: parent.verticalCenter
                        source: model.icon
                        color: Style.icon02Color
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: model.displayName
                        color: Style.font02Color
                        font: Style.fontH1
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    Layout.bottomMargin: 16
                    Layout.minimumHeight: 2
                    Layout.maximumHeight: 2
                    color: Style.surface03Color
                }

                Grid {
                    id: padSection

                    Layout.fillWidth: true
                    Layout.bottomMargin: PlanckGUI.views.isAspect16x9 ? 16 : 32

                    rowSpacing: padsListView.padSpacing
                    columnSpacing: padsListView.padSpacing
                    columns: padsListView.padColumns

                    Repeater {
                        id: padRepeater
                        model: sectionModel
                        Item {
                            width: padsListView.padWidth
                            height: padsListView.padHeight

                            MouseArea {
                                anchors.fill: parent
                                enabled: model.enabled
                                onClicked: {
                                    padModeSelect.padViewDeckModeSelect.padViewMode = model.identifier
                                    padModeSelect.padViewDeckModeSelect.hide()
                                }
                                opacity: model.enabled ? 1 : 0.25

                                Rectangle {
                                    anchors.fill: parent
                                    color: {
                                        if (model.current) {
                                            parent.pressed ? Style.active02Color : Style.active01Color
                                        } else {
                                            parent.pressed ? Style.surface03Color : Style.surface02Color
                                        }
                                    }
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 150
                                        }
                                    }
                                    radius: 24
                                }

                                Text {
                                    objectName: "PadModeSelectButtonText"
                                    text: model.name
                                    anchors.centerIn: parent
                                    color: model.current ? Style.fontInverted02Color : Style.font02Color
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 150
                                        }
                                    }
                                    font: Style.mainFont(20)
                                }
                            }
                        }
                    }
                }
            }
            ScrollBar.vertical: ScrollBar {
                policy: padsListView.contentHeight > padsListView.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                background: null
            }
        }
    }

    Component.onCompleted: padViewDeckModeSelect.hide() // to reset when UI is reloaded via F5
}
