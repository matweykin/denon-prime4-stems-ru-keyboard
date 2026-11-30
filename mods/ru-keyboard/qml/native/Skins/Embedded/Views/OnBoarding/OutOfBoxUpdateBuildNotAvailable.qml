import QtQuick 2.15
import QtQuick.Layouts 1.15
import UIKit.Style
import UIKit.Icons 1.0 as Icons

Rectangle {
    id: buildNotAvailableScreen
    color: Style.surface01Color

    property bool done: false

    property bool outOfBoxUpdateActive: PlanckGUI.views.outOfBoxUpdateScreenShowing

    onOutOfBoxUpdateActiveChanged: {
        if (!outOfBoxUpdateActive) {
            done = true
        }
    }
    Component.onCompleted: {
        if (!outOfBoxUpdateActive) {
            done = true
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 16

        Icons.Negative104x104 {
            Layout.alignment: Qt.AlignHCenter
            color: Style.error01Color
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 8
            text: (Math.scI18n ? Math.scI18n.t("Обновлений нет") : "Обновлений нет")
            font: Style.makeFont(Style.fontDisplay.family, 48, Font.Normal)
            color: Style.font02Color
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 40
            text: (Math.scI18n ? Math.scI18n.t("Выключите устройство") : "Выключите устройство")
            font: Style.fontH1
            color: Style.font01Color
        }
    }
}
