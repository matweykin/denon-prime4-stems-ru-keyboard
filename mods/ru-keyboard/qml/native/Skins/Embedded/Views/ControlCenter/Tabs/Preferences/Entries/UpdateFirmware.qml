import QtQuick 2.12
import "Base"

PrefsButtonEntry {
    enabled: !PlanckGUI.views.updaterController.isChecking
    text: (Math.scI18n ? Math.scI18n.t("Режим обновления прошивки") : "Режим обновления прошивки")
    buttonText: PlanckGUI.views.updaterController.isChecking ? (Math.scI18n ? Math.scI18n.t("Проверка…") : "Проверка…") : (Math.scI18n ? Math.scI18n.t("Параметры") : "Параметры")
    onClicked: PlanckGUI.views.updaterController.updateFromComputer()
}
