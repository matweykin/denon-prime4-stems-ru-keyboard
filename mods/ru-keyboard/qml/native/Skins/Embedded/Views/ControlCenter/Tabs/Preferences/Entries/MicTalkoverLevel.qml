import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.device.isJC11
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Уровень Talkover") : "Уровень Talkover")
        prop: Planck.getProperty("/Client/Preferences/MicTalkoverLevel")
    }
}
