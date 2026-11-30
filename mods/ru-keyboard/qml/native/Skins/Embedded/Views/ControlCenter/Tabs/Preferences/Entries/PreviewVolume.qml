import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.preview.hasTrim
    sourceComponent: PrefsSliderEntry {
        readonly property int sliderValue: prop.translator.value * 100

        text: (Math.scI18n ? Math.scI18n.t("Громкость предпрослушивания") : "Громкость предпрослушивания")
        prop: Planck.getProperty("/Engine/Mixer/Preview/Trim/Knob")
        sliderValueText: sliderValue + "%"
    }
}
