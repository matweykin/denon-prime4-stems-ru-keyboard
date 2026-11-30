import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.ui.preferences.hasMasterLimiter || Config.audio.hasLimiter
    sourceComponent: PrefsSliderEntry {
        readonly property int unnormalized: prop.translator.unnormalized

        text: (Math.scI18n ? Math.scI18n.t("Лимитер Master") : "Лимитер Master")
        prop: Planck.getProperty("/Client/Preferences/MasterLimiter")
        reversed: true
        sliderValueText: {
            // The limiter in DSP 1.12 is a bit broken and doesn't do what it should. In haste to release 1.3.1, this
            // mapping workaround was implemented.
            // TODO: When DSP is fixed, use the string value from translator and 'Off' for max value.
            switch (unnormalized) {
                case 13:
                    return "Off"
                case 12:
                    return "18 dB"
                case 11:
                    return "15 dB"
                case 10:
                    return "12 dB"
                case 9:
                    return "9 dB"
                case 8:
                    return "6 dB"
                case 7:
                    return "3 dB"
                case 6:
                    return "0 dB"
                default:
                    console.log("WARNING: Invalid master limiter value!")
                    return ""
            }
        }
    }
}
