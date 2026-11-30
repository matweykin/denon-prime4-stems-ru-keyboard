import QtQuick 2.12
import StateMap 1.0
import "../../Entries/Base"

PrefsConditionalEntry {
    id: recordGain

    readonly property QObjProperty prop: Planck.getProperty("/Client/Preferences/RecordingGain")

    active: prop.translator
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Уровень записи") : "Уровень записи")
        prop: recordGain.prop
    }
}
