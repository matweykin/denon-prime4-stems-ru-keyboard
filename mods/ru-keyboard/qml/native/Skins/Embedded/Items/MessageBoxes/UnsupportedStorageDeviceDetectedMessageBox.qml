import QtQuick
import Planck 1.0

Item {
    Connections {
        target: Planck.librarianController
        enabled: !PlanckGUI.views.outOfBoxUpdateScreenShowing
        function onUnsupportedStorageDeviceDetected(name) {
			return
            let messageObject = {
                id: "UnsupportedStorageDeviceDetected" + name,
                title: (Math.scI18n ? Math.scI18n.t("Формат не поддерживается") : "Формат не поддерживается"),
                message: `Формат накопителя «${name}» не поддерживается. Отформатируйте его в exFAT или FAT32.`,
                options: Prompt.Ok,
            }
            PlanckGUI.views.prompts.post(messageObject)
        }
    }
}
