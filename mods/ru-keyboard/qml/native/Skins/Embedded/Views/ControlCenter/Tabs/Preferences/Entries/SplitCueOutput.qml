import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.audio.hasSplitCueSWControl
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Выход Split Cue") : "Выход Split Cue")
        prop: Config.device.isJC11
            ? Planck.getProperty("/Client/Preferences/InvertSplit")
            : Planck.getProperty("/Engine/Mixer/Cue/CueMix/InvertSplit")
    }
}
