import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Формат времени") : "Формат времени")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/TimeDisplayMode")
}
