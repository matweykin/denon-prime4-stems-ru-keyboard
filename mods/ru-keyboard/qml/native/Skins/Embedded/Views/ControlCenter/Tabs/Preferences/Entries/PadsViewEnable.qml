import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.ui.hasPadsUI
    sourceComponent: SwitchEntry {
        objectName: "Preferences_Entry"

        readonly property QObjProperty prop: Planck.getProperty("/GUI/PadsViewEnabled")

        text: (Math.scI18n ? Math.scI18n.t("Пэды исполнения") : "Пэды исполнения")
        checked: prop.translator.state
        onClicked: prop.translator.state = !prop.translator.state
    }
}
