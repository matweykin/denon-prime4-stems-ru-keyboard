import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.rampDownTime.canStore
    sourceComponent: PrefsSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Время остановки") : "Время остановки")
        icon.source: Qt.resolvedUrl("img/icon_stoptime.png")
        prop: Planck.getProperty("/Client/Preferences/RampDownTime")
    }
}
