import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Фильтр тональности") : "Фильтр тональности")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/KeyCompatibility")
}
