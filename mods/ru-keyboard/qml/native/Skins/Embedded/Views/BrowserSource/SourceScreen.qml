import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Planck
import EngineOS.UI.Style

import Common as CommonItems
import "../DriveSelect" as DriveSelect
import "../StorageMode" as StorageMode

FocusScope {
    id: sourceScreen
    objectName: "SourceScreen"

    property point menuOffset: Qt.point(0, 0)

    property int headerHeight: 80
    property int collapsedContentWidth: 520

    readonly property SourceScreenViewControllerInterface controller: PlanckGUI.views.sourceScreenView
    readonly property bool isPortrait: PlanckGUI.views.isPortrait
	readonly property alias expandTransitionRunning: expandTransition.running
	Keys.enabled: sourceScreen.visible && !root.messageBoxOpen
	Keys.onUpPressed: controller.navigation().decrementIndex()
	Keys.onDownPressed: controller.navigation().incrementIndex()
	Keys.onReturnPressed: scSourceEnter()
	Keys.onEnterPressed: scSourceEnter()
	Keys.onEscapePressed: controller.close()

    function scSourceEnter() {
        const nav = controller.navigation()
        const sources = Planck.librarianController.browserSourceControllerPtr()
        const available = nav.availableSourceIndex >= 0
        const model = available ? sources.availableSourceModel() : sources.connectedSourceModel()
        const row = available ? nav.availableSourceIndex : nav.connectedSourceIndex
        const name = row >= 0 ? String(model.data(model.index(row, 0), root.scSourceNameRole)).trim() : ""
        const streaming = root.scSourceTypeText(model, row) === "Streaming"
        if (streaming && name === "Apple Music") { root.scOpen("applemusic"); return }
        if (streaming && ["TIDAL", "Tidal", "SoundCloud", "Beatport LINK"].indexOf(name) >= 0) {
            if (root.scScope && root.scSources.indexOf(root.scScope) >= 0) root.scOpen(root.scScope)
            return
        }
        nav.enter()
    }

    visible: planckQuickView.isMainScreen && controller.visible

    onVisibleChanged: {
        if (visible) {
            root.closeDialogs()
            forceActiveFocus()
        }
    }

    function closeSourceScreen() {
        if (visible) {
            controller.close()
        }
    }

    Connections {
        target: root
        enabled: sourceScreen.visible
        function onCurrentOverlayChanged() {
            sourceScreen.closeSourceScreen()
        }
    }

    CommonItems.ActionTranslatorStateChangeNotifier {
        prop: Planck.getProperty("/GUI/CloseDialogs")
        enabled: sourceScreen.visible
        onChanged: sourceScreen.closeSourceScreen()
    }

    CommonItems.ActionTranslatorStateChangeNotifier {
        prop: Planck.getProperty("/Qml/CloseCurrentDialog")
        enabled: sourceScreen.visible
        onChanged: sourceScreen.closeSourceScreen()
    }

    DriveSelect.EjectDialog {}
    StorageMode.StorageModeOverlay {
        view: PlanckGUI.views.storageMode
    }

    Rectangle {
        anchors.fill: parent
        color: Style.surface01Color
        opacity: controller.expanded ? 1 : 0.8
    }

    Rectangle {
        x: contentColumn.x
        y: contentColumn.y
        width: contentColumn.width
        height: contentColumn.height
        radius: 16
        color: Style.surface02Color
        visible: !controller.expanded
    }

    MouseArea {
        anchors.fill: parent
        onClicked: sourceScreen.closeSourceScreen()
        enabled: !controller.expanded
    }

    Column {
        id: contentColumn
        objectName: "SourceScreenContentColumn"

        readonly property int availableHeight: parent.height - y

        SourceScreenHeader {
            width: parent.width
            height: sourceScreen.headerHeight
        }

        Flickable {
            id: content
            objectName: "SourceScreenFlickable"

            width: parent.width
            topMargin: 4

            contentHeight: sourcesColumn.height
            clip: true

            function ensureItemVisible(item) {
                if (item) {
                    const itemTop = item.mapToItem(content, 0, 0).y
                    const itemBottom = itemTop + item.height

                    if (itemTop < 0) {
                        content.contentY = content.contentY + itemTop
                    } else if (itemBottom > content.height) {
                        content.contentY = content.contentY + (itemBottom - content.height)
                    }
                }
            }

            Column {
                id: sourcesColumn
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                }

                spacing: 64

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    height: connectedSource.contentHeight
                    radius: 16
                    color: Style.surface02Color

                    ConnectedSource {
                        objectName: "ConnectedSource"
                        id: connectedSource
                        anchors.fill: parent
                        focus: true
                        interactive: false
                        currentIndex: PlanckGUI.views.sourceScreenView.navigation().connectedSourceIndex
                        onCurrentItemChanged: content.ensureItemVisible(currentItem)
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    height: availableSourceLayout.height +
                        availableSourceLayout.anchors.topMargin +
                        availableSourceLayout.anchors.bottomMargin
                    radius: 16
                    color: Style.surface02Color
                    visible: controller.expanded

                    ColumnLayout {
                        id: availableSourceLayout
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: availableSource.cellPadding * 2
                        }
                        spacing: availableSource.cellPadding * 2

                        Text {
                            text: (Math.scI18n ? Math.scI18n.t("Подключить новые источники") : "Подключить новые источники")
                            font: Style.fontH0
                            color: Style.font02Color
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            height: 2
                            color: Style.surface03Color
                        }
                        AvailableSource {
                            id: availableSource
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: contentHeight
                            Layout.margins: -cellPadding //remove unwanted extra padding caused by cell padding
                            interactive: false
                            columnCount: sourceScreen.isPortrait ? 3 : 5
                            currentIndex: PlanckGUI.views.sourceScreenView.navigation().availableSourceIndex
                            onCurrentItemChanged: content.ensureItemVisible(currentItem)
                        }
                    }
                }
            }

            ScrollBar.vertical: ScrollBar {
                policy: content.contentHeight > content.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                background: null
            }
        }
    }

    states: [
        State {
            name: "collapsed"
            when: !controller.expanded
            PropertyChanges {
                target: contentColumn
                x: sourceScreen.menuOffset.x
                y: sourceScreen.menuOffset.y
                width: sourceScreen.collapsedContentWidth
            }
            PropertyChanges {
                target: content
                height: Math.min(
                    content.contentHeight + content.topMargin + content.bottomMargin,
                    contentColumn.availableHeight - content.y
                )
            }
            PropertyChanges {
                target: sourcesColumn
                anchors.leftMargin: 16
                anchors.rightMargin: 16
            }
        },
        State {
            name: "expanded"
            when: controller.expanded
            PropertyChanges {
                target: contentColumn
                x: 0
                y: 0
                width: sourceScreen.width
            }
            PropertyChanges {
                target: content
                height: contentColumn.availableHeight - content.y
            }
            PropertyChanges {
                target: sourcesColumn
                anchors.leftMargin: sourceScreen.isPortrait ? 16 : 80
                anchors.rightMargin: sourceScreen.isPortrait ? 16 : 80
            }
        }
    ]

    transitions: [
        Transition {
            id: expandTransition
            from: "collapsed"
            to: "expanded"
            ParallelAnimation {
                PropertyAnimation {
                    target: contentColumn
                    property: "x"
                    duration: Style.animationDuration
                }
                PropertyAnimation {
                    target: contentColumn
                    property: "y"
                    duration: Style.animationDuration
                }
            }
            ParallelAnimation {
                PropertyAnimation {
                    target: contentColumn
                    property: "width"
                    duration: Style.animationDuration
                }
                PropertyAnimation {
                    target: content
                    property: "height"
                    duration: Style.animationDuration
                }
            }
            ParallelAnimation {
                PropertyAnimation {
                    target: sourcesColumn
                    property: "anchors.leftMargin"
                    duration: Style.animationDuration
                }
                PropertyAnimation {
                    target: sourcesColumn
                    property: "anchors.rightMargin"
                    duration: Style.animationDuration
                }
            }
        }
    ]
}
