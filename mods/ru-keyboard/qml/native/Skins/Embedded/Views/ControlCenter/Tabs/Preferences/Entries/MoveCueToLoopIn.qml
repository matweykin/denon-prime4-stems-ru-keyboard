import QtQuick 2.12
import "Base"

TwoStateTranslatorSwitchEntry {
    text: (Math.scI18n ? Math.scI18n.t("Переместить Cue в начало Loop") : "Переместить Cue в начало Loop")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/CueToLoopIn")
}
