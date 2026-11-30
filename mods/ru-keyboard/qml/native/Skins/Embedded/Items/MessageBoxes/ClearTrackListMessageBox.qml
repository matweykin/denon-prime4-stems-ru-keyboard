import QtQuick 2.15
import Planck 1.0

Item {
    signal show()
    onShow: {
        let messageObject = {
            id: "ClearTrackListMessageBox",
            type: Prompt.Warning,
            message: (Math.scI18n ? Math.scI18n.t("Очистить список Prepare?") : "Очистить список Prepare?"),
            options: Prompt.Yes | Prompt.No,
        }
        let prompt = PlanckGUI.views.prompts.post(messageObject)
        prompt.finished.connect(role => {
            if (role === Prompt.AcceptRole) {
                Planck.librarianController.preparelistController.clearDisplayedPreparelist()
            }
        })
    }

    // Planck isn't available if the ClearListTrackListMessageBox is destroyed,
    // this happens when the view changes and the StatusBar creates different buttons
    Component.onDestruction: PlanckGUI.views.prompts.drop("ClearTrackListMessageBox")
}
