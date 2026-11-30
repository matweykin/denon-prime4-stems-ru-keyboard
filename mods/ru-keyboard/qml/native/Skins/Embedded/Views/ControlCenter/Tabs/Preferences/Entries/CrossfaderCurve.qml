import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.audio.hasCrossFaderCurveSWControl
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Кривая") : "Кривая")
        icon.source: Qt.resolvedUrl("img/icon_xfader.png")
        prop: Planck.getProperty("/Engine/Mixer/CrossfaderCurve")
        sliderValueItem: null
        sliderWidth: PrefsComponentSizes.SliderWidths.Smaller
    }
}
