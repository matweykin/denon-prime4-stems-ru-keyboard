import QtQuick 2.12
import "Base"

TimeSliderEntry {
    text: (Math.scI18n ? Math.scI18n.t("Предупреждение о конце трека") : "Предупреждение о конце трека")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/TrackEndWarningTime")
}
