import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.deck.hasConfigurableNudgeSensitivity
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Чувствительность Nudge") : "Чувствительность Nudge")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/NudgeSensitivity")
    }
}
