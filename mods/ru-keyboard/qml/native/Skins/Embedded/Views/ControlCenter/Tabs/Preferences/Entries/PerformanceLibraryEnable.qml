import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property PerformanceViewControllerInterface control: PlanckGUI.views.performanceViewController

    active: control && control.visible && control.libraryView

    sourceComponent: SwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Библиотека Performance") : "Библиотека Performance")

        readonly property PerformanceViewLibraryInterface libraryView: control.libraryView

        checked: libraryView.visibleSettingValue
        onClicked: libraryView.performanceLibraryEnableClicked()
    }
}
