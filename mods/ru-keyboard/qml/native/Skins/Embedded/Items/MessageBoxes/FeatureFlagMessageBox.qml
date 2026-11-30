import QtQuick 2.15
import Planck 1.0

Item {
    Connections {
        target: PlanckGUI.views.featureView
        function onVisibleChanged() {
            if (PlanckGUI.views.featureView.visible) {
                let messageObject = {
                    title: (Math.scI18n ? Math.scI18n.t("Доступны новые функции") : "Доступны новые функции"),
                    message: (Math.scI18n ? Math.scI18n.t("Перезапустите устройство, чтобы применить изменения.") : "Перезапустите устройство, чтобы применить изменения."),
                    options: [
                        { text: "Ignore", role: Prompt.RejectRole },
                        { text: "Reboot", role: Prompt.AcceptRole },
                    ],
                }
                let prompt = PlanckGUI.views.prompts.post(messageObject)
                prompt.finished.connect(role => {
                    PlanckGUI.views.featureView.visible = false
                    if (role === Prompt.AcceptRole) {
                        Planck.quit(QuitReasons.FeatureUnlocked)
                    }
                })
            }
        }
    }
}
