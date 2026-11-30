import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    property TransitionFxViewInterface view
    active: view && view.transitionFxEffectNames.length > 1

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Текущий") : "Текущий")
        values: view.transitionFxEffectNames
        currentValue: view.transitionFxEffectName
        onSelected: index => view.setTransitionFxEffectName(values[index])
        entryWidth: PrefsComponentSizes.ListEntryButton.Default
    }
}
