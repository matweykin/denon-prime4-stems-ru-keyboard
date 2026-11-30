import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.ui.preferences.hasCueSolo
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Режим Cue Solo") : "Режим Cue Solo")
        prop: Planck.getProperty("/Client/Preferences/CueSolo")
    }
}
