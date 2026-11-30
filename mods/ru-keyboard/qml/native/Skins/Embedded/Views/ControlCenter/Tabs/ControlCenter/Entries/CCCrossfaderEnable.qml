import QtQuick 2.12
import StateMap 1.0
import "Base"

CCConditionalEntry {
    active: Config.ui.crossfaderEnableControl
    sourceComponent: TwoStateTranslatorButtonEntry {
        prop: Planck.getProperty("/Engine/Mixer/EnableXfader")
        text: (Math.scI18n ? Math.scI18n.t("Кроссфейдер") : "Кроссфейдер")
        icon.source: Qt.resolvedUrl("img/icon_xfader.png")
    }
}
