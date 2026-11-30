import QtQuick 2.0
import EngineOS.UI.Style 1.0

Item {
    width: 200
    height: 100

    Text {
        anchors.centerIn: parent
        color: Style.font02Color
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        text: (Math.scI18n ? Math.scI18n.t("Коснитесь деки, чтобы загрузить плейлист") : "Коснитесь деки, чтобы загрузить плейлист")
        font {
            family: root.robotoMediumFontLoader.name
            pixelSize: 30
        }

        Rectangle {
            anchors {
                fill: parent
                margins: -30
            }
            z: -1
            color: Style.systemBlue01Color
            radius: 15
        }
    }
}
