import QtQuick 2.15
import Planck 1.0

Item {
    signal show()
    onShow: {
        let messageObject = {
            id: "ClearStemsQueueMessageBox",
            type: Prompt.Warning,
            title: (Math.scI18n ? Math.scI18n.t("Очистить очередь обработки Stems?") : "Очистить очередь обработки Stems?"),
            message: (Math.scI18n ? Math.scI18n.t("Очистка удалит треки Stems из очереди и остановит текущую обработку.") : "Очистка удалит треки Stems из очереди и остановит текущую обработку."),
            options: Prompt.Ok | Prompt.Cancel,
        }
        let prompt = PlanckGUI.views.prompts.post(messageObject)
        prompt.finished.connect(role => {
            if (role === Prompt.AcceptRole) {
                Planck.librarianController.stemsQueueManager.abortRenderTracks()
            }
        })
    }

    // Planck isn't available if the ClearStemsQueueMessageBox is destroyed,
    // this happens when the view changes and the StatusBar creates different buttons
    Component.onDestruction: PlanckGUI.views.prompts.drop("ClearStemsQueueMessageBox")
}
