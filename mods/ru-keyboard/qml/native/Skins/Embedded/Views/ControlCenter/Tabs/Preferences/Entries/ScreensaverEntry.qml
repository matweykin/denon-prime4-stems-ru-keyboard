import QtQuick 2.12
import StateMap 1.0
import Planck 1.0
import QtQuick.Layouts 1.12
import EngineOS.UI.Controls 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.ui.hasScreenSaver
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Таймер заставки") : "Таймер заставки")
        prop: Planck.getProperty("/Client/Preferences/ScreensaverTimeout")

        MouseArea {
            id: tapHandler

            width: 220
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom

            onClicked: PlanckGUI.views.screensaverView.previewPressed()
        }
    }
}
