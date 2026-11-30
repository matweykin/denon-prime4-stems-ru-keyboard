import QtQuick 2.12
import StateMap 1.0
import "Base"

ButtonSwitchEntry {
    text: (Math.scI18n ? Math.scI18n.t("Установить часовой пояс вручную") : "Установить часовой пояс вручную")
    readonly property QObjProperty pAutoset: Planck.getProperty("/Client/Preferences/TimeZoneAutoset")

    checked: !pAutoset.translator.state
    onClicked: pAutoset.translator.state = !pAutoset.translator.state

    buttonUrl: Qt.resolvedUrl("img/icon_settings.png")
    onButtonClicked: Planck.getProperty("/GUI/ShowTimeZoneView").translator.state = true
    buttonOpacity: !pAutoset.translator.state
}
