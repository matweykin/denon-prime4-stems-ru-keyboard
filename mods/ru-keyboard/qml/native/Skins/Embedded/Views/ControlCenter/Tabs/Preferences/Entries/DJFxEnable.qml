import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.ui.hasDJFxUI && !Config.device.hasDJFxDisplays
    sourceComponent: SwitchEntry {
        objectName: "Preferences_Entry"

        readonly property QObjProperty prop: Planck.getProperty("/GUI/FxViewEnabled")

        text: (Math.scI18n ? Math.scI18n.t("Основной FX") : "Основной FX")
        checked: prop.translator.state
        onClicked: prop.translator.state = !prop.translator.state
    }
}
