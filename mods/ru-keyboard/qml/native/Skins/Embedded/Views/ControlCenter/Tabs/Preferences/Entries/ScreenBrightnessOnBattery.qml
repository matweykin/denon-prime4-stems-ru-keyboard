import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property PreferencesViewInterface view: PlanckGUI.views.preferencesView
    active: Planck.powerStatusControl.hasBattery && view
    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Экран при питании от батареи") : "Экран при питании от батареи")
        values: view.screenBrightnessValues
        currentValue: view.screenBrightnessBatteryPower
        onSelected: index => {
            view.screenBrightnessBatteryPower = values[index]
        }
    }
}
