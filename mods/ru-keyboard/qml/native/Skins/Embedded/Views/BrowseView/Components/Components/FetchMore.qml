import QtQuick 2.0
import Planck 1.0
import EngineOS.UI.Style 1.0
import "../../../../Items"

Row {
    spacing: 10
    visible: row.modelData.specialFlags & SpecialTrackFlags.Fetching
    anchors.centerIn: parent

    Text {
        anchors.verticalCenter: parent.verticalCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        text: (Math.scI18n ? Math.scI18n.t("Загрузка треков…") : "Загрузка треков…")
        font {
            pixelSize: 20
            family: root.robotoLightFontLoader.name
        }
        color: Style.font02Color
    }

    Spinner {
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 40
        running: true
        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }
        }
    }
}
