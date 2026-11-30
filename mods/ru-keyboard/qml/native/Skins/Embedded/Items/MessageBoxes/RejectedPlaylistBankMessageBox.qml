import QtQuick 2.15
import Planck 1.0

Item {
    Connections {
        target: Planck.librarianController.playlistBankController
        function onRejectedPlaylistBankAssignment() {
            let messageObject = {
                id: "RejectedPlaylistBankAssignment",
                type: Prompt.Warning,
                message: (Math.scI18n ? Math.scI18n.t("Не удалось назначить Playlist Bank.") : "Не удалось назначить Playlist Bank."),
                options: Prompt.Ok,
            }
            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                Planck.librarianController.playlistBankController.playlistBankDialogVisible = false
            })
        }
    }
}
