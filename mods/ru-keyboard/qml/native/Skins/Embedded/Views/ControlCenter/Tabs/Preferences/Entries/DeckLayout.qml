import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property PerformanceViewControllerInterface control: PlanckGUI.views.performanceViewController

    active: control &&
        control.visible &&
        control.layoutController &&
        control.layoutController.layoutSetting &&
        control.layoutController.layoutSetting.visible

    enabled: control.deckController.showLayerB

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Раскладка дек") : "Раскладка дек")
        spacing: 20

        readonly property PerformanceViewSettingStringMap layoutSetting: control.layoutController.layoutSetting

        values: layoutSetting.settingNames
        currentValue: layoutSetting.currentName
        onSelected: index => {
            layoutSetting.setCurrentIndex(index)
        }
    }
}
