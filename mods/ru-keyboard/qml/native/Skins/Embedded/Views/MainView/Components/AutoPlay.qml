import QtQuick 2.0
import StateMap 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0
import "../../../Items"

Rectangle {
    width: 159
    height: 49
    antialiasing: true
    radius: 5
    color: autoPlayEnabled ? Style.active01Color : "transparent"
    Behavior on color {
        ColorAnimation {
            duration: 200
        }
    }

    border.width: 3
    border.color: autoPlayEnabled ? Style.active01Color : Style.surface03Color
    Behavior on border.color {
        ColorAnimation {
            duration: 200
        }
    }

    property QObjProperty pAutoPlay: Planck.getProperty("/Client/Preferences/Profile/Application/AutoPlay")
    property bool autoPlayEnabled: pAutoPlay && pAutoPlay.translator ? pAutoPlay.translator.state : false

    AIRAutoButton {
        anchors.fill: parent
        prop: pAutoPlay

        Text {
            anchors.fill: parent
            font: contFont.font
            text: (Math.scI18n ? Math.scI18n.t("ДАЛЕЕ") : "ДАЛЕЕ")
            color: autoPlayEnabled ? Style.fontInverted02Color : Style.font01Color
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            AIRFont {
                id: contFont
                pointSizeF: 19
                family: root.robotoRegularFontLoader.name
            }
        }
    }
}
