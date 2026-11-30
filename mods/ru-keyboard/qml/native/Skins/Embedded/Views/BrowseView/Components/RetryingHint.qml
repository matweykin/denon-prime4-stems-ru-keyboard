import QtQuick 2.5
import airQuick 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0

Rectangle {
    anchors.horizontalCenter: parent.horizontalCenter
    y: -5
    z: 1
    width: hintText.implicitWidth + 30
    height: 46
    color: Style.systemOrange01Color
    radius: 5
    antialiasing: true
    opacity: show ? 1 : 0
    visible: opacity > 0

    property bool show: false
    property string providerName: "provider"

    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation {
                duration: 200
            }
            NumberAnimation {}
        }
    }

    Text {
        id: hintText
        anchors {
            centerIn: parent
            verticalCenterOffset: 2.5
        }

		text: root.scT((Math.scI18n ? Math.scI18n.t("ОЖИДАНИЕ") : "ОЖИДАНИЕ")) + " " + root.scBrand(providerName).toUpperCase()
        color: Style.font02Color
        font {
            pixelSize: 22
            family: root.robotoMediumFontLoader.name
        }
    }
}
