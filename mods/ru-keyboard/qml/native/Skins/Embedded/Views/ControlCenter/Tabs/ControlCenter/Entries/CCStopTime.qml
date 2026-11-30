import QtQuick 2.12
import EngineOS.UI.Style 1.0
import "Base"

CCConditionalEntry {
    active: Config.audio.rampDownTime.canStore
    sourceComponent: QObjPropertySliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Время остановки") : "Время остановки")
        prop: Planck.getProperty("/Client/Preferences/RampDownTime")
        leftHintComponent: Text {
            text: (Math.scI18n ? Math.scI18n.t("БЫСТРО") : "БЫСТРО")
            color: Style.font02Color
            font: Style.fontH5
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        rightHintComponent: Text {
            text: (Math.scI18n ? Math.scI18n.t("МЕДЛЕННО") : "МЕДЛЕННО")
            color: Style.font02Color
            font: Style.fontH5
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
