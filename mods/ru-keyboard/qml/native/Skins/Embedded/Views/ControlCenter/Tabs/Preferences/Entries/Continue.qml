import QtQuick 2.12
import StateMap 1.0
import "Base"

SwitchEntry {
    readonly property QObjProperty pAutoPlay: Planck.getProperty("/Client/Preferences/Profile/Application/AutoPlay")

    icon.source: Qt.resolvedUrl("img/icon_continue.png")
    text: (Math.scI18n ? Math.scI18n.t("Продолжить") : "Продолжить")
    checked: pAutoPlay.translator.state
    onClicked: pAutoPlay.translator.state = !pAutoPlay.translator.state
}
