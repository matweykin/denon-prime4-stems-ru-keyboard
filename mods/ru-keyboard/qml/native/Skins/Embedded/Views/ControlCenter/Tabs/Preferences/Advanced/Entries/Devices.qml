import QtQuick 2.12
import "../../Entries/Base"

SectionWithModel {
    label: (Math.scI18n ? Math.scI18n.t("Устройства") : "Устройства")
    model: PlanckGUI.getHostModel()
    delegate: PrefsValueEntry {
        readonly property string pingString: connected ? `${ping} ms` : ""
        text: uuid ?? ""
        value: `${name}, ${appId}, ${appVersion}${pingString}`
    }
}
