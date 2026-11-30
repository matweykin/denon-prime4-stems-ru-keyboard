import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property PerformanceViewControllerInterface control: PlanckGUI.views.performanceViewController

    active: control && control.visible && control.deckController && control.deckController.deckCountSetting
    visible: active && control.deckController.deckCountSetting.visible

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Деки") : "Деки")
        spacing: 20

        readonly property PerformanceViewSettingStringMap deckCountSetting: control.deckController.deckCountSetting

        values: deckCountSetting.settingNames
        currentValue: deckCountSetting.currentName
        onSelected: index => deckCountSetting.setCurrentIndex(index)
    }
}
