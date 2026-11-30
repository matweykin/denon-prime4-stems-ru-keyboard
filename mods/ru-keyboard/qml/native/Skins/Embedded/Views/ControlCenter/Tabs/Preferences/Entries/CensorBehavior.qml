import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasSilentCue || !!(Planck.getProperty("/Engine/Deck1/SilentCue") && Planck.getProperty("/Engine/Deck1/SilentCue").translator)
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Действие кнопки Censor") : "Действие кнопки Censor")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/CensorBehavior")
    }
}
