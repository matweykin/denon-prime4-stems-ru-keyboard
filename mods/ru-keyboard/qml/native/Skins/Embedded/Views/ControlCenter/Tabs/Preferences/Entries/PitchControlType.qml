import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.hasPitchControl
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Тип управления Pitch") : "Тип управления Pitch")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/PitchBendAction")
    }
}
