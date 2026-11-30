import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property PerformanceViewControllerInterface control: PlanckGUI.views.performanceViewController

    active: control

    sourceComponent: SwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Новый интерфейс") : "Новый интерфейс")
        checked: control.visible
        onClicked: control.visibleToggle()
    }
}
