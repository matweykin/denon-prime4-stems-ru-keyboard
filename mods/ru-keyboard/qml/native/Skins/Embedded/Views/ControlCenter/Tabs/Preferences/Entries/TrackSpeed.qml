import QtQuick
import Planck
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasTrackSpeed
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Скорость трека") : "Скорость трека")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/TrackSpeed")
    }
}
