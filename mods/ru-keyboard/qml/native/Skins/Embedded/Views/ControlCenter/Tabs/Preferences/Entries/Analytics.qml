import QtQuick 2.12
import StateMap 1.0
import Planck 1.0
import "Base"

SwitchEntry {
    readonly property QObjProperty pAnalyticsEnabled: Planck.getProperty("/Client/AnalyticsEnabled")

    text: (Math.scI18n ? Math.scI18n.t("Отправлять анонимную статистику использования") : "Отправлять анонимную статистику использования")
    checked: pAnalyticsEnabled.translator.state
    onClicked: {
        // This switch acts as a button and should only change its visual state when the user confirms a restart
        // This line prevents the UI from updating prematurely
		pAnalyticsEnabled.translator.state = !pAnalyticsEnabled.translator.state
    }
}
