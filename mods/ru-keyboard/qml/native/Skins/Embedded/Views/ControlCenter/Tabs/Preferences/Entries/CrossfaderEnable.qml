import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.ui.crossfaderEnableControl
    sourceComponent: SwitchEntry {
        readonly property QObjProperty pXfader: Planck.getProperty("/Engine/Mixer/EnableXfader")

        text: (Math.scI18n ? Math.scI18n.t("Включено") : "Включено")
        icon.source: Qt.resolvedUrl("img/icon_xfader.png")
        checked: pXfader.translator.state
        onClicked: pXfader.translator.state = !pXfader.translator.state
    }
}
