import QtQuick 2.15
import QtQuick.Layouts 1.15

import EngineOS.UI.Style 1.0
import EngineOS.UI.Controls 1.0

import Planck 1.0
import "../../Items"

Rectangle {
    id: entry

    height: 72
    color: Style.surface02Color
    radius: 2

    RowLayout {
        anchors {
            fill: parent
            margins: 8
            leftMargin: 20
            rightMargin: 90
        }
        spacing: 20

        Text {
            color: Style.font02Color
            font: Style.fontH1
            text: (Math.scI18n ? Math.scI18n.t("Синхронизировать с декой") : "Синхронизировать с декой")
            Layout.alignment: Qt.AlignLeft
        }

        Item {
            Layout.alignment: Qt.AlignLeft
            Layout.fillWidth: true
        }

        DeckSettingControl {}
    }
}
