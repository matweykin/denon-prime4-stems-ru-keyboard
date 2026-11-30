import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Поведение Hot Cue на паузе") : "Поведение Hot Cue на паузе")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/PausedHotCueBehaviour")
}
