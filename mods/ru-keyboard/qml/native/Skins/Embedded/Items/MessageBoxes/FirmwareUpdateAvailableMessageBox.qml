import QtQuick 2.15
import Planck 1.0

Item {
    readonly property bool updateAvailable: PlanckGUI.views.updaterController.notifyOnlineUpdate
    readonly property string latestVersion: PlanckGUI.views.updaterController.latestOnlineVersion
    readonly property string latestVersionToShow: PlanckGUI.views.updaterController.latestOnlineVersionForDisplay
    readonly property bool isCurrentReleaseBuild: PlanckGUI.views.updaterController.isCurrentReleaseBuild

	onUpdateAvailableChanged: {
		return
        if (!updateAvailable || latestVersion === "") {
            return
        }

        let messageObject = {
            id: "FirmwareUpdateAvailable",
            type: Prompt.Info,
            title: (Math.scI18n ? Math.scI18n.t("Обновить сейчас") : "Обновить сейчас"),
            options: [
                { text: "Remind Later", role: Prompt.RejectRole },
                { text: "Update", role: Prompt.AcceptRole },
            ],
        }
        let prompt = PlanckGUI.views.prompts.post(messageObject)
        prompt.message = Qt.binding(
            () =>
                `New firmware ${latestVersionToShow} available.${isCurrentReleaseBuild ? "<br><br>Visit https://enginedj.com/downloads<br>for more information." : ""}`
        )
        prompt.finished.connect(role => {
            switch (role) {
                case Prompt.AcceptRole:
                    PlanckGUI.views.updaterController.updateOnline()
                    break
            }
        })
        PlanckGUI.views.updaterController.setNotificationShown(true)
    }
}
