import QtQuick
import QtQuick.Layouts

import EngineOS.UI.Controls
import EngineOS.UI.Style

import UIKit.Icons as Icons

import Planck

Item {
    id: messageBox
    objectName: "OneLibraryMessageBox"

    property string pendingDevicePath: ""

    component LibraryChoiceCard: Button {
        id: card

        property Component iconComponent
        property alias title: titleLabel.text
        signal chosen()

        focusPolicy: Qt.TabFocus
        onClicked: card.chosen()

        background: Rectangle {
            radius: 16
            color: card.down || card.visualFocus ? Style.focus02Color : Style.surface03Color
            Behavior on color {
                ColorAnimation {
                    duration: Style.colorAnimationDuration
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 24

                Loader {
                    Layout.alignment: Qt.AlignHCenter
                    sourceComponent: card.iconComponent
                }

                Text {
                    id: titleLabel
                    Layout.alignment: Qt.AlignHCenter
                    horizontalAlignment: Text.AlignHCenter
                    color: Style.font02Color
                    font: Style.fontH1
                }
            }
        }
    }

    readonly property Component extrasComponent: Item {
        id: extras

        readonly property MessageBoxViewInterface view: PlanckGUI.views.prompts.getView(planckQuickView.screenLocation)

        implicitWidth: layout.implicitWidth
        implicitHeight: layout.implicitHeight

        focus: true

        property bool hasStartedNavigating: false
        Keys.onPressed: event => {
            if (!hasStartedNavigating && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                hasStartedNavigating = true
                event.accepted = true
                oneLibraryCard.forceActiveFocus(event.key === Qt.Key_Tab ? Qt.TabFocusReason : Qt.BacktabFocusReason)
            }
        }

        Component.onCompleted: {
            oneLibraryCard.KeyNavigation.tab = engineLibraryCard
            oneLibraryCard.KeyNavigation.backtab = cancelButton
            engineLibraryCard.KeyNavigation.tab = cancelButton
            engineLibraryCard.KeyNavigation.backtab = oneLibraryCard
            cancelButton.KeyNavigation.tab = oneLibraryCard
            cancelButton.KeyNavigation.backtab = engineLibraryCard

            extras.forceActiveFocus()
        }

        ColumnLayout {
            id: layout
            anchors.fill: parent
            spacing: 24

            RowLayout {
                Layout.fillWidth: true
                spacing: 24

                LibraryChoiceCard {
                    id: oneLibraryCard
                    objectName: "OneLibraryMessageBox_OneLibraryCard"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 280
                    Layout.preferredHeight: 280
                    iconComponent: Icons.OneLibrary {
                        color: Style.icon02Color
                    }
                    title: "OneLibrary"
                    activeFocusOnTab: true
                    onChosen: extras.view.onClosed(Prompt.OneLibraryRole)
                }

                LibraryChoiceCard {
                    id: engineLibraryCard
                    objectName: "OneLibraryMessageBox_EngineLibraryCard"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 280
                    Layout.preferredHeight: 280
                    iconComponent: Icons.Engine104x104 {
                        color: Style.icon02Color
                    }
                    title: "Engine DJ"
                    activeFocusOnTab: false
                    onChosen: extras.view.onClosed(Prompt.EngineLibraryRole)
                }
            }

            Rectangle {
                id: cancelButtonBackground
                Layout.alignment: Qt.AlignHCenter
                width: cancelLabel.implicitWidth + 80
                height: cancelLabel.implicitHeight + 50
                radius: height / 2
                color: cancelButton.down || cancelButton.visualFocus ? Style.active01Color : Style.surface03Color
                Behavior on color {
                    ColorAnimation {
                        duration: Style.colorAnimationDuration
                    }
                }

                Text {
                    id: cancelLabel
                    anchors.centerIn: parent
                    text: (Math.scI18n ? Math.scI18n.t("Отмена") : "Отмена")
                    color: Style.font02Color
                    font: Style.fontH1
                }

                Button {
                    id: cancelButton
                    objectName: "OneLibraryMessageBox_CancelButton"
                    anchors.fill: parent
                    focusPolicy: Qt.TabFocus
                    activeFocusOnTab: false
                    onClicked: extras.view.onClosed(Prompt.RejectRole)
                }
            }
        }
    }

    function onFinished(role) {
        const controller = Planck.librarianController.librarySelectionController
        switch (role) {
            case Prompt.OneLibraryRole:
                controller.chooseOneLibrary(messageBox.pendingDevicePath)
                break
            case Prompt.EngineLibraryRole:
                controller.chooseEngineLibrary(messageBox.pendingDevicePath)
                break
            default:
                controller.cancel(messageBox.pendingDevicePath)
                break
        }
    }

    property int scNextRequestSeq: 0
    property var scPendingRequests: ({})

    Timer {
        id: scRequestWatchdog
        interval: 250
        repeat: true
        running: false
        onTriggered: messageBox.scExpirePendingRequests(Date.now())
    }

    function scHasRegisteredDatabaseUuid(devicePath) {
        if (!devicePath) {
            return false
        }
        const dc = Planck.librarianController ? Planck.librarianController.devicesController : null
        if (!dc || typeof dc.getDatabaseUuid !== "function") {
            return false
        }
        const uuid = String(dc.getDatabaseUuid(devicePath) || "").trim()
        return uuid.length > 0 && !/^0+$/.test(uuid.replace(/[{}-]/g, ""))
    }

    function scFinishSelection(devicePath, seq, useEngineLibrary) {
        const pending = messageBox.scPendingRequests[devicePath]
        if (!pending || pending.seq !== seq) {
            return
        }
        delete messageBox.scPendingRequests[devicePath]
        if (Object.keys(messageBox.scPendingRequests).length === 0) {
            scRequestWatchdog.stop()
        }
        const controller = Planck.librarianController ? Planck.librarianController.librarySelectionController : null
        if (!controller) {
            return
        }
        if (useEngineLibrary && messageBox.scHasRegisteredDatabaseUuid(devicePath)) {
            controller.chooseEngineLibrary(devicePath)
        } else {
            controller.chooseOneLibrary(devicePath)
        }
    }

    function scExpirePendingRequests(nowMs) {
        for (const path of Object.keys(messageBox.scPendingRequests)) {
            const pending = messageBox.scPendingRequests[path]
            if (pending && nowMs - pending.startedAt >= 1500) {
                const seq = pending.seq
                const xhr = pending.xhr
                messageBox.scFinishSelection(path, seq, false)
                if (xhr) {
                    try { xhr.abort() } catch (e) {}
                }
            }
        }
        if (Object.keys(messageBox.scPendingRequests).length === 0) {
            scRequestWatchdog.stop()
        }
    }

    Connections {
        target: Planck.librarianController.librarySelectionController
        function onSelectionRequested(devicePath) {
            messageBox.pendingDevicePath = devicePath
            const controller = Planck.librarianController.librarySelectionController
            const prev = devicePath ? messageBox.scPendingRequests[devicePath] : null
            if (prev) {
                delete messageBox.scPendingRequests[devicePath]
                if (prev.xhr) {
                    try { prev.xhr.abort() } catch (e) {}
                }
            }
            if (!devicePath || !messageBox.scHasRegisteredDatabaseUuid(devicePath)) {
                if (Object.keys(messageBox.scPendingRequests).length === 0) {
                    scRequestWatchdog.stop()
                }
                controller.chooseOneLibrary(devicePath)
                return
            }
            const seq = (messageBox.scNextRequestSeq = (messageBox.scNextRequestSeq + 1) || 1)
            const xhr = new XMLHttpRequest()
            messageBox.scPendingRequests[devicePath] = {
                seq: seq,
                startedAt: Date.now(),
                xhr: xhr,
            }
            scRequestWatchdog.start()
            xhr.onreadystatechange = function() {
                if (xhr.readyState !== 4) {
                    return
                }
                let converted = false
                if (xhr.status === 200 && xhr.responseText) {
                    try {
                        const body = JSON.parse(xhr.responseText)
                        converted = !!(body && body.converted === true)
                    } catch (e) {
                        converted = false
                    }
                }
                messageBox.scFinishSelection(devicePath, seq, converted)
            }
            xhr.open("GET", "http://127.0.0.1:8080/v1/enginex/library-status?path=" + encodeURIComponent(devicePath))
            xhr.send()
        }
    }

    Connections {
        target: Planck.librarianController.devicesController
        function onDeviceRemoved(path, databaseUuid) {
            if (path && messageBox.scPendingRequests[path]) {
                const prev = messageBox.scPendingRequests[path]
                delete messageBox.scPendingRequests[path]
                if (prev.xhr) {
                    try { prev.xhr.abort() } catch (e) {}
                }
                if (Object.keys(messageBox.scPendingRequests).length === 0) {
                    scRequestWatchdog.stop()
                }
            }
            if (path === messageBox.pendingDevicePath) {
                PlanckGUI.views.prompts.drop("OneLibrarySelection")
            }
        }
    }
}
