import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    property MicFxViewInterface view
    active: view

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Выбор Mic FX") : "Выбор Mic FX")
        values: view.micFxEffectNames
        currentValue: view.micFxEffectName
        onSelected: index => {
            view.setMicFxEffectName(values[index])
        }
    }
}
