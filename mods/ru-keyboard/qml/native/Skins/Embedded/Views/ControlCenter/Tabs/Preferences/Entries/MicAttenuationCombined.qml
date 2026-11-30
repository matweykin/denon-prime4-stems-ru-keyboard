import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.mic.attenuation === "Combined"
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Ослабление") : "Ослабление")
        prop: Planck.getProperty("/Client/Preferences/MicAttenuation")
    }
}
