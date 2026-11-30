import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.device.isJC11
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Восстановление уровня Talkover") : "Восстановление уровня Talkover")
        prop: Planck.getProperty("/Client/Preferences/MicTalkoverResume")
    }
}
