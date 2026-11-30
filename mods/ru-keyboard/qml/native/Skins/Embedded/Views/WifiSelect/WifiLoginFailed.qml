import QtQuick 2.15
import Planck 1.0

Item {
    Connections {
        target: Planck.librarianController.wifiController
        enabled: target.isWifiEnabled
        function onLoginFailed(reason) {
            if (!target.wifiSelectionVisible) return
			const pShow = Planck.getProperty("/GUI/ShowWifiView")
			const wifiVisible = !!((pShow && pShow.translator && pShow.translator.state) ||
			                       (target && (target.wifiSelectionVisible || target.passwordDialogVisible)) ||
			                       (typeof onBoardingWizardVisible !== "undefined" && onBoardingWizardVisible))
			const isPlaying = [1, 2, 3, 4].some(d => {
				const p = Planck.getProperty("/Engine/Deck" + d + "/PlayState")
				return !!(p && p.translator && p.translator.state)
			})
			if (!wifiVisible || isPlaying || reason === "lost-connection") return
            if (reason === "Operation aborted") {
                // User hit cancel button, ignoring
                return
            }

            let message = (() => {
                if (reason === "connect-failed") {
                    return "Failed to connect to Wi-Fi network."
                } else if (reason === "invalid-key") {
                    return "Password was not accepted."
                } else if (reason === "lost-connection") {
                    return "Lost connection to Wi-Fi network."
                }

                return reason
            })()
            let messageObject = {
                id: "WifiLoginFailed",
                title: (Math.scI18n ? Math.scI18n.t("Не удалось подключиться к Wi‑Fi") : "Не удалось подключиться к Wi‑Fi"),
                message: message,
                options: Prompt.Ok,
            }
            PlanckGUI.views.prompts.post(messageObject)
        }
    }
}
