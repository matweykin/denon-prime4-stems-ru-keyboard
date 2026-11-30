import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    readonly property PerformanceViewControllerInterface control: PlanckGUI.views.performanceViewController

    active: control && control.visible && control.waveformController && control.waveformController.waveformCountSetting

    visible: active && control.waveformController.waveformCountSetting.visible

    sourceComponent: ListEntry {
        text: (Math.scI18n ? Math.scI18n.t("Волновые формы") : "Волновые формы")
        spacing: 20

        readonly property PerformanceViewSettingStringMap waveformCountSetting: control.waveformController
            .waveformCountSetting

        values: waveformCountSetting.settingNames
        currentValue: waveformCountSetting.currentName
        onSelected: index => waveformCountSetting.setCurrentIndex(index)
    }
}
