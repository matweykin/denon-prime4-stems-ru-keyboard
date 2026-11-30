import QtQuick 2.15
import Planck 1.0

Item {
    Connections {
        target: Planck.librarianController.playlistBankController
        function onUnsupportedPlaylistStored(listType) {
            let messageObject = {
                id: "UnsupportedPlaylistBank",
                type: Prompt.Warning,
                message: (Math.scI18n ? Math.scI18n.t("Этот тип списка или источника нельзя использовать с Playlist Bank.") : "Этот тип списка или источника нельзя использовать с Playlist Bank."),
                options: Prompt.Ok,
            }
            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                Planck.librarianController.playlistBankController.playlistBankDialogVisible = false
            })
        }
    }
}
