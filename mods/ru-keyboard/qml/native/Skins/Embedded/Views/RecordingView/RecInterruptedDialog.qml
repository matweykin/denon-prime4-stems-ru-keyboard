import QtQuick 2.15
import Planck 1.0

Item {
    Connections {
        target: Planck.recordingViewController
        function onRecordingFailed() {
            if (!Planck.getProperty("/GUI/RecordingView").translator.state) {
                let messageObject = {
                    type: Prompt.Warning,
                    title: (Math.scI18n ? Math.scI18n.t("Ошибка записи") : "Ошибка записи"),
                    message: Planck.recordingViewController.errorMessage(),
                    options: Prompt.Ok,
                }
                PlanckGUI.views.prompts.post(messageObject)
            }
        }
    }
}
