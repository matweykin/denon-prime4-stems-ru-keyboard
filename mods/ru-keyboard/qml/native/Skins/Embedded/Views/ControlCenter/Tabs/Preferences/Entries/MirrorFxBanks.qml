import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property FxSettingsViewInterface view: PlanckGUI.views.fxSettings
    active: view && Config.device.hasFavouriteFx
    sourceComponent: SwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Синхронизировать избранные банки FX") : "Синхронизировать избранные банки FX")
        checked: view.mirrorFxBanks
        onClicked: view.mirrorFxBanks = !view.mirrorFxBanks
    }
}
