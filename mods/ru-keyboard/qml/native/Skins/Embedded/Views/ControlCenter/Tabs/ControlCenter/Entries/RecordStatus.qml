import QtQuick 2.15
import QtQuick.Layouts 1.15

import EngineOS.UI.Style 1.0
import Planck 1.0
import "Base"

CCConditionalEntry {
    readonly property bool hasRecorder: Config.audio.hasRecorder
    readonly property bool isPortrait: PlanckGUI.views.isPortrait
    readonly property bool hasHardwareRecordingButton: Config.device.hasHardwareRecordingButton

    active: hasRecorder && isPortrait && !hasHardwareRecordingButton
    sourceComponent: TwoStateTranslatorButtonEntry {
        id: buttonEntry
        prop: Planck.getProperty("/GUI/RecordingView")
        text: (Math.scI18n ? Math.scI18n.t("Запись") : "Запись")
        icon.source: "qrc:/Skins/UIKit/Icons/Record.png"

        states: [
            State {
                name: "Paused"
                when: Planck.recordingViewController.state === RecordingViewStateController.Paused
                PropertyChanges {
                    target: buttonEntry
                    text: (Math.scI18n ? Math.scI18n.t("Открыть запись") : "Открыть запись")
                    iconText: Planck.getProperty("/Engine/Mixer/Recorder/RecordTime").translator.string
                }
            },
            State {
                name: "Recording"
                extend: "Paused"
                when: Planck.recordingViewController.state === RecordingViewStateController.Recording
                PropertyChanges {
                    target: buttonEntry
                    upColor: Style.systemRed01Color
                }
            }
        ]
    }
}
