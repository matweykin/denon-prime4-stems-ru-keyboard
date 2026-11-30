import QtQuick 2.15
import Planck 1.0

Item {

    property bool scInternalPending: false
    property bool scInternalReady: false
    property bool scInternalSelected: false
    property bool scInternalExpired: false
    property string scOriginalSource: ""
    property real scInternalEnded: 0 // when the last attempt ended
    property bool scSourceDrive: false // Engine's last hasSourceDriveChanged
    // The last source the browser showed other than the internal drive.
    property string scLastSource: ""
    readonly property var scSelectingDevice: Planck.getProperty("/Client/Librarian/DevicesController/IsSelectingDevice").translator
    function scCurrentSource() {
        const model = Planck.librarianController.browserSourceControllerPtr().model()
        // Native BrowserSource roles: Identifier = 257, IsCurrent = 265.
        for (let row = 0; row < model.rowCount(); row++) {
            const index = model.index(row, 0)
            if (model.data(index, 265)) return model.data(index, 257)
        }
        return ""
    }
    // The internal drive is Engine's save drive only: it holds nothing to browse and
    // is hidden from the Sources list. The browser goes back to the source it showed
    // before; with none left (start-up, that drive removed) the Sources list opens,
    // as when nothing is selected, and the user picks one.
    function scRestoreSource(back) {
        if (scCurrentSource() !== "/data/enginex/stream-save") return
        const sources = Planck.librarianController.browserSourceControllerPtr()
        const model = sources.model()
        for (let row = 0; back && row < model.rowCount(); row++) {
            const index = model.index(row, 0)
            if (model.data(index, 257) === back) {
                sources.forceSelect(index)
                return
            }
        }
        if (!PlanckGUI.views.sourceScreenView.visible) PlanckGUI.views.sourceScreenView.onQuickSourceButtonClicked()
    }
    // At start-up, with nothing browsed and one local drive, browse it on every model.
    // To Engine the internal save drive is a second drive, so its own single-source
    // auto-select stopped and the Sources list opened at every start. The only drive is
    // a row whose identifier is a path (another deck's drive over Engine Link is
    // net://…), other than the internal drive and the read-only demo devices (type 6).
    // Re-check on each try within the 15 x 2 s window so a late-mounting drive is
    // picked and a second drive arriving during start-up stops selection; wait while
    // an internal save or native device selection is running, and stop once any real
    // source has been browsed. select() is what a tap does and loads the library.
    property int scStartTries: 0
    function scOnlyDrive() {
        const model = Planck.librarianController.browserSourceControllerPtr().model()
        let only = ""
        for (let row = 0; row < model.rowCount(); row++) {
            const index = model.index(row, 0)
            const id = String(model.data(index, 257) || "")
            if (!id.startsWith("/") || id === "/data/enginex/stream-save" || model.data(index, 259) === 6) continue
            if (only) return null
            only = id
        }
        return only
    }
    function scStartOnlyDrive() {
        const cur = scCurrentSource() || ""
        if (scLastSource !== "" || (cur !== "" && cur !== "/data/enginex/stream-save")) return
        scStartTries = 0
        scSelectStartDrive()
    }
    function scSelectStartDrive() {
        const cur = scCurrentSource() || ""
        if (scLastSource !== "" || (cur !== "" && cur !== "/data/enginex/stream-save") || scStartTries >= 15) return
        scStartTries++
        let multi = false
        if (!scInternalPending && !(scSelectingDevice && scSelectingDevice.state)) {
            const drive = scOnlyDrive()
            if (drive === null) multi = true
            else if (drive) {
                const sources = Planck.librarianController.browserSourceControllerPtr()
                const model = sources.model()
                for (let row = 0; row < model.rowCount(); row++) {
                    const index = model.index(row, 0)
                    if (model.data(index, 257) === drive) {
                        sources.select(index)
                        break
                    }
                }
            }
        }
        const after = scCurrentSource() || ""
        if (!multi && scStartTries < 15 && scLastSource === "" && (after === "" || after === "/data/enginex/stream-save")) scStartSelect.start()
    }
    Timer {
        id: scStartSelect
        interval: 2000
        onTriggered: scSelectStartDrive()
    }
    // Engine itself browses the internal drive (it remembered it at start-up, or the
    // drive being browsed went away): leave it unless our own selection is running.
    function scLeaveInternal() {
        if (!scInternalPending) scRestoreSource(scLastSource)
    }
    function scFinishInternal() {
        if (!scInternalPending) return
        if (!(scInternalReady && scInternalSelected) && (!scInternalExpired || scSelectingDevice.state)) return
        scSaveTimeout.stop()
        scRestoreSource(scOriginalSource || scLastSource)
        scInternalPending = false
        scInternalEnded = Date.now()
    }
    function scInternalFailed() {
        if (!scInternalPending) return
        scInternalExpired = true
        scRestoreSource(scOriginalSource || scLastSource)
        // Expiry cannot cancel a native job. Keep its restore target until
        // completion, while allowing the stock warning to report the failure.
        scInternalPending = scSelectingDevice.state
        scInternalEnded = Date.now()
        Planck.librarianController.streamingInterfaceController.checkSourceDriveAvailability()
    }
    // Every request Engine makes gets one attempt (NetEase opened several times in one
    // Engine run asks again each time the save drive was lost). A request within 3 s
    // of the last attempt's end is that attempt's own outcome, the warning raised
    // again after a failure or a drive that did not hold, and shows the stock warning
    // instead of trying again.
    function scTryInternalSave() {
        if (scInternalPending) return !scInternalExpired
        if (Date.now() - scInternalEnded < 3000) return false
        const librarian = Planck.librarianController
        const path = "/data/enginex/stream-save"
        if (!librarian.isDeviceRegistered(path) || !librarian.isStreamingStorageCandidate(path)) return false
        scInternalPending = true
        scInternalReady = false
        scInternalSelected = false
        scInternalExpired = false
        // Provider selection can emit no-source before its browser change completes.
        Qt.callLater(function() {
            const current = scCurrentSource()
            scOriginalSource = current === path ? "" : current
            scSaveTimeout.start()
            // Engine reports no change for what already holds: the drive browsed now,
            // or a save drive it has already accepted.
            scInternalSelected = current === path
            scInternalReady = scSourceDrive
            if (scInternalSelected && scInternalReady) scFinishInternal()
            else {
                if (scInternalSelected && librarian.streamingInterfaceController && librarian.streamingInterfaceController.checkSourceDriveAvailability)
                    librarian.streamingInterfaceController.checkSourceDriveAvailability()
                librarian.browserSourceControllerPtr().select(path)
            }
        })
        return true
    }
    Timer {
        id: scSaveTimeout
        interval: 10000
        onTriggered: scInternalFailed()
    }
    Connections {
        target: scSelectingDevice
        function onStateChanged() {
            if (!scSelectingDevice.state) Qt.callLater(scFinishInternal)
        }
    }
    Connections {
        target: Planck.librarianController.browserSourceControllerPtr()
        function onCurrentChanged(index) {
            const id = target.model().data(index, 257)
            if (id !== "/data/enginex/stream-save") {
                if (id) scLastSource = id
                if (scInternalPending) scOriginalSource = id
            } else if (scInternalPending) {
                scInternalSelected = true
                Qt.callLater(scFinishInternal)
            } else Qt.callLater(scLeaveInternal)
        }
    }
    Connections {
        target: Planck.librarianController.streamingInterfaceController
        function onHasSourceDriveChanged(available) {
            scSourceDrive = available
            if (!scInternalPending) return
            scInternalReady = available
            Qt.callLater(scFinishInternal)
        }
        function onShowNoSourceAvailableDialog() {
            if (scTryInternalSave()) return
            let messageObject = {
                id: "StreamingNoSourceAvailableDialog",
                title: (Math.scI18n ? Math.scI18n.t("Нет доступного накопителя") : "Нет доступного накопителя"),
                message:
                    "Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.",
                options: Prompt.Ok,
            }
            PlanckGUI.views.prompts.post(messageObject)
        }
    }

    Component.onCompleted: {
        Planck.librarianController.streamingInterfaceController.checkSourceDriveAvailability()
        Qt.callLater(scLeaveInternal)
        Qt.callLater(scStartOnlyDrive)
    }
}
