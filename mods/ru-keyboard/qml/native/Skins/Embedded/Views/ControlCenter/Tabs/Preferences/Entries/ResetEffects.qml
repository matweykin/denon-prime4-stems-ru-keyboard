import QtQuick 2.12
import Planck 1.0
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    id: entry
    readonly property FxSettingsViewInterface view: PlanckGUI.views.fxSettings
    active: view
    sourceComponent: PrefsButtonEntry {
        objectName: "Preferences_Entry"
        text: (Math.scI18n ? Math.scI18n.t("Сбросить настройки эффектов") : "Сбросить настройки эффектов")
        buttonText: (Math.scI18n ? Math.scI18n.t("Сброс") : "Сброс")
        onClicked: view.resetToDefault()
    }
}
