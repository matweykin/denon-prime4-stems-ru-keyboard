import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property SweepFxViewInterface view: PlanckGUI.views.sweepFxSettings
    active: view && Config.ui.preferences.hasFilterExtremeType && !Config.ui.hasSweepFxSelectionPopup

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Тип крайних значений Filter") : "Тип крайних значений Filter")
        values: view.filterExtremeTypes
        currentValue: view.filterExtremeType
        onSelected: index => {
            view.filterExtremeType = values[index]
        }
    }
}
