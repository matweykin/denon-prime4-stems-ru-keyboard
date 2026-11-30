import QtQuick 2.12
import StateMap 1.0
import "Base"

UberConditionalEntry {
    active: Config.audio.hasRecorder && !Config.device.hasHardwareRecordingButton

    sourceComponent: UberButton {
        readonly property QObjProperty pRecordingView: Planck.getProperty("/GUI/RecordingView")

        text: (Math.scI18n ? Math.scI18n.t("Запись") : "Запись")
        icon.source: Qt.resolvedUrl("img/icon_record.png")
        onClicked: pRecordingView.translator.state = true
    }
}
