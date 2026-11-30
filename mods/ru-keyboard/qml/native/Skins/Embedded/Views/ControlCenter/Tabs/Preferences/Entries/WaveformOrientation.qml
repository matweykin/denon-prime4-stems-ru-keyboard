import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property PerformanceViewControllerInterface control: PlanckGUI.views.performanceViewController

    active: control &&
        control.visible &&
        control.waveformController &&
        control.waveformController.waveformOrientationSetting

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Ориентация волновой формы") : "Ориентация волновой формы")
        spacing: 20

        readonly property PerformanceViewSettingStringMap waveformOrientationSetting: control.waveformController
            .waveformOrientationSetting

        values: waveformOrientationSetting.settingNames
        currentValue: waveformOrientationSetting.currentName
        onSelected: index => waveformOrientationSetting.setCurrentIndex(index)
    }
}
