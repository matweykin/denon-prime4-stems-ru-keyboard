import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Точка начала трека") : "Точка начала трека")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/DefaultPlayBackPosition")
}
