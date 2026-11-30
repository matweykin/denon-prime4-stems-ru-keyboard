import QtQuick 2.12
import StateMap 1.0
import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0
import "Base"

CCConditionalEntry {
    active: Config.ui.crossfaderContourControl && !Config.ui.hasMixerMenu

    sourceComponent: QObjPropertySliderEntry {
        prop: Planck.getProperty("/Engine/Mixer/CrossfaderCurve")
        text: (Math.scI18n ? Math.scI18n.t("Кривая кроссфейдера") : "Кривая кроссфейдера")
        leftHintComponent: Item {
            ColoredImage {
                anchors.centerIn: parent
                source: Qt.resolvedUrl("img/icon_xfader_left.png")
                color: Style.disabled01Color
                width: 24
                height: 24
            }
        }
        rightHintComponent: Item {
            ColoredImage {
                anchors.centerIn: parent
                source: Qt.resolvedUrl("img/icon_xfader_right.png")
                color: Style.disabled01Color
                width: 24
                height: 24
            }
        }
    }
}
