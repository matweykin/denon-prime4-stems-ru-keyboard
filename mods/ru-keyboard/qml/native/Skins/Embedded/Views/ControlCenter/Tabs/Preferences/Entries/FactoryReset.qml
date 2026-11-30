import QtQuick 2.15
import Planck 1.0
import "Base"

PrefsButtonEntry {
    buttonText: (Math.scI18n ? Math.scI18n.t("Сброс к заводским настройкам") : "Сброс к заводским настройкам")
    onClicked: {
        let messageObject = {
            type: Prompt.Warning,
            message:
                "Будут удалены все пользовательские настройки и пароли, а устройство вернётся к заводским параметрам. Во время сброса оно перезагрузится.",
            options: Prompt.Cancel | Prompt.Ok,
        }
        let prompt = PlanckGUI.views.prompts.post(messageObject)
        prompt.finished.connect(role => {
            if (role === Prompt.AcceptRole) {
                Qt.callLater(() => Planck.quit(QuitReasons.FactoryReset, true))
            }
        })
    }
}
