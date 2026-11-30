import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import UIKit.Style
import UIKit.Elements 1.0

Rectangle {
    id: outOfBoxWelcome
    color: Style.surface01Color

    property bool done: false
    property bool outOfBoxUpdateActive: PlanckGUI.views.outOfBoxUpdateScreenShowing

    onOutOfBoxUpdateActiveChanged: {
        if (!outOfBoxWelcome) {
            done = true
        }
    }
    Component.onCompleted: {
        if (!outOfBoxWelcome) {
            done = true
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 56

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: (Math.scI18n ? Math.scI18n.t("Добро пожаловать в Engine DJ") : "Добро пожаловать в Engine DJ")
            font: Style.makeFont(Style.fontDisplay.family, 64, Font.Normal)
            color: Style.font02Color
        }

        SecondaryButton {
            objectName: "StartYourJourneyButton"
            implicitWidth: 300
            implicitHeight: 80
            surfaceColor: Style.surface02Color
            labelFont: Style.fontH0
            labelText: (Math.scI18n ? Math.scI18n.t("Начать работу") : "Начать работу")
            onClicked: outOfBoxWelcome.done = true
        }
    }

    SecretTapArea {}

    Image {
        anchors.fill: parent
        readonly property string screenGeometryTag: `${PlanckGUI.views.isPortrait ? "_portrait" : PlanckGUI.views.isAspect16x9 ? "_16x9" : ""}`
        source: Qt.resolvedUrl(`./img/OutOfBoxWelcomeScreen${screenGeometryTag}.png`)
    }
}
