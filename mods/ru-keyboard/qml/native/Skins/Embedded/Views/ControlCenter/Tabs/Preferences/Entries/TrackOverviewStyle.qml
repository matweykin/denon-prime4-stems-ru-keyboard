import QtQuick 2.12
import StateMap 1.0
import Planck 1.0
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Вид общей волновой формы") : "Вид общей волновой формы")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/TrackOverviewStyle")
}
