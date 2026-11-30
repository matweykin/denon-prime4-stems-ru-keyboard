import QtQuick 2.12
import Planck 1.0
import StateMap 1.0
import "Base"

UberConditionalEntry {
    readonly property QObjProperty pSoundSwitchView: Planck.getProperty("/GUI/SoundSwitchView")
    readonly property QObjProperty pSoundSwitchEnabled: Planck.getProperty("/GUI/SoundSwitchViewEnabled")

    active: pSoundSwitchView.translator
    visible: active && pSoundSwitchEnabled.translator && pSoundSwitchEnabled.translator.state
    sourceComponent: UberButton {
        text: (Math.scI18n ? Math.scI18n.t("Освещение") : "Освещение")
        icon.source: Qt.resolvedUrl("img/icon_lighting.png")
        onClicked: pSoundSwitchView.translator.state = true
    }
}
