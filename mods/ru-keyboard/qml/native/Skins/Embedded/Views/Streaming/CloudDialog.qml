import QtQuick 2.15
import Planck 1.0

Item {
    Connections {
        target: Planck.librarianController.streamingCloudController

        function onDatabaseAlreadyLatest(providerName) {
            let messageObject = {
                id: "CloudDialogDatabaseAlreadyLatest",
                title: providerName,
                message: (Math.scI18n ? Math.scI18n.t("База данных обновлена.") : "База данных обновлена."),
                options: Prompt.Ok,
            }
            PlanckGUI.views.prompts.post(messageObject)
        }

        function onDatabaseNotLatest(providerName, path) {
            let messageObject = {
                id: "CloudDialogDatabaseNotLatest",
                type: Prompt.Warning,
                title: providerName,
                message: (Math.scI18n ? Math.scI18n.t("Во время загрузки база данных Dropbox будет недоступна.") : "Во время загрузки база данных Dropbox будет недоступна."),
                options: Prompt.Cancel | Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                switch (role) {
                    case Prompt.AcceptRole: {
                        Planck.librarianController.streamingCloudController.fetchLatestDatabase(providerName, path)
                        break
                    }
                    case Prompt.RejectRole: {
                        Planck.librarianController.streamingInterfaceController.cancelUpdateSpinner()
                        Planck.librarianController.streamingInterfaceController.cancelClearSpinner()
                        break
                    }
                }
            })
        }

        function onDatabaseNotFound(providerName) {
            let messageObject = {
                id: "CloudDialogDatabaseNotFound",
                title: providerName,
                message: (Math.scI18n ? Math.scI18n.t("База данных не найдена.") : "База данных не найдена."),
                options: Prompt.Ok,
            }
            PlanckGUI.views.prompts.post(messageObject)
        }

        function onRemoveDatabaseCheck(providerName, path) {
            let messageObject = {
                id: "CloudDialogRemoveDatabaseCheck",
                type: Prompt.Warning,
                title: providerName,
                message:
                    "This action will delete the Dropbox database from the local drive. Any Dropbox tracks will be unloaded from decks.",
                options: Prompt.Cancel | Prompt.Ok,
            }

            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                switch (role) {
                    case Prompt.AcceptRole: {
                        Planck.librarianController.streamingCloudController.removeCloudDatabase(providerName, path)
                        break
                    }
                    case Prompt.RejectRole: {
                        Planck.librarianController.streamingInterfaceController.cancelUpdateSpinner()
                        Planck.librarianController.streamingInterfaceController.cancelClearSpinner()
                        break
                    }
                }
            })
        }
    }
}
