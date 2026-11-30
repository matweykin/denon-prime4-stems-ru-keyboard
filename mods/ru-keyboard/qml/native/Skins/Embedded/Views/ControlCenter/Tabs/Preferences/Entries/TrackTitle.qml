import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Название трека") : "Название трека")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/DisplayFileName")
}
