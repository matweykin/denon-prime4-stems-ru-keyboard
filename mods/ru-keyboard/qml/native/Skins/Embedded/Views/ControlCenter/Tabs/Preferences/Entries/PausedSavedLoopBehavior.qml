import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Поведение сохранённого Loop на паузе") : "Поведение сохранённого Loop на паузе")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/PausedSavedLoopBehavior")
}
