import QtQuick 2.15
import Planck 1.0

Item {
    readonly property NetworkApplicationVersionObserver observer: Planck.networkApplicationVersionObserver
    Connections {
        target: observer
        function onHostWithNewerApplicationVersionFound(name) {
            let messageObject = {
                id: "NewerVersionInformation",
                title: (Math.scI18n ? Math.scI18n.t("Версия прошивки не совпадает") : "Версия прошивки не совпадает"),
                message:
                    "Players with different firmware versions detected. Please upgrade all players to the same version to ensure proper operation.",
                options: Prompt.Ok,
            }
            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => observer.notificationAccepted())
        }
    }
}
