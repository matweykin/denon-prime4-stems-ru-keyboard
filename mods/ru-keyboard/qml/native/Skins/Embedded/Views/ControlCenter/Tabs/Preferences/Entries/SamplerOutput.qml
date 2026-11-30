import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.audio.hasSampler
    sourceComponent: StringMapTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Выход сэмплера") : "Выход сэмплера")
        prop: Planck.getProperty("/Client/Preferences/SamplerOutput")
    }
}
