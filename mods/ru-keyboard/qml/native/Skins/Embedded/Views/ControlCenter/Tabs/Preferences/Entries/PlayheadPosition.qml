import QtQuick 2.15
import "Base"

PrefsSliderEntry {
    text: (Math.scI18n ? Math.scI18n.t("Положение воспроизведения") : "Положение воспроизведения")
    prop: Planck.getProperty("/Client/Preferences/PlayheadPosition")
    from: prop.translator.minimum
    to: prop.translator.maximum
    sliderValueItem: null
}
