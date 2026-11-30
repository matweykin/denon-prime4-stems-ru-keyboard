import QtQuick 2.15
import Planck 1.0

Item {
    Connections {
        target: Planck.timeDateController
        function onSystemTimeZoneSetFailed() {
            let messageObject = {
                id: "TimeZoneErrorDialog",
                type: Prompt.Warning,
                message: (Math.scI18n ? Math.scI18n.t("Не удалось установить часовой пояс.") : "Не удалось установить часовой пояс."),
                options: Prompt.Ok,
            }
            PlanckGUI.views.prompts.post(messageObject)
        }
    }
}
