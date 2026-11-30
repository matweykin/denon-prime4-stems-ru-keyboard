import QtQuick
import Planck
import "Base"

PrefsConditionalEntry {
    readonly property PerformanceViewControllerInterface control: PlanckGUI.views.performanceViewController

    active: control &&
        control.visible &&
        control.deckController &&
        control.deckController.deckStyleSetting &&
        control.deckController.deckStyleSetting.visible

    enabled: control.deckController.showLayerB

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Тип деки") : "Тип деки")
        spacing: 20

        readonly property PerformanceViewSettingStringMap deckStyleSetting: control.deckController.deckStyleSetting

        values: deckStyleSetting.settingNames
        currentValue: deckStyleSetting.currentName
        onSelected: deckStyleSetting.setCurrentIndex(index)
    }
}
