import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property PerformanceViewControllerInterface controller: PlanckGUI.views.performanceViewController

    active: controller && controller.visible && controller.deckController && controller.deckController.deckSwapSetting
    visible: active && controller.deckController.deckSwapSetting.visible

    enabled: controller.deckController.showLayerB

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Поменять деки местами") : "Поменять деки местами")
        spacing: 20

        readonly property PerformanceViewSettingStringMap deckSwapSetting: controller.deckController.deckSwapSetting

        values: deckSwapSetting.settingNames
        currentValue: deckSwapSetting.currentName
        onSelected: index => {
            deckSwapSetting.setCurrentIndex(index)
        }
    }
}
