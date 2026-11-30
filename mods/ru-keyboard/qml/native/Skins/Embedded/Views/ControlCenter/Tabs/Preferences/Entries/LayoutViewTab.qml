import QtQuick 2.12
import QtQuick.Layouts 1.12
import QtQuick.Controls 2.15
import Planck 1.0

import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0
import "Base"

RowLayout {
    Layout.preferredHeight: 80
    spacing: 20

    readonly property ViewStateControllerInterface control: PlanckGUI.views.performanceViewController
        .viewStateController

    Repeater {
        model: 5

        FlatButton {
            objectName: "ViewPresetButton"
            Layout.preferredHeight: 50
            Layout.preferredWidth: 100
            text: (Math.scI18n ? Math.scI18n.t("Вид %1") : "Вид %1").arg(index + 1)
            property bool isSelected: index + 1 === root.scViewActive
            textColor: isSelected ? Style.fontInverted02Color : Style.font01Color
            onClicked: root.scViewSelect(index + 1)
            background: Rectangle {
                color: isSelected ? Style.active01Color : Style.surface03Color
                radius: Math.min(height, width)
                Behavior on color {
                    ColorAnimation {
                        duration: Style.colorAnimationDuration
                    }
                }
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
    }

    FlatButton {
        objectName: "SaveCurrentViewButton"
        Layout.preferredHeight: 50
        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
        text: (Math.scI18n ? Math.scI18n.t("Сохранить вид") : "Сохранить вид")
        onClicked: root.scViewSave()
        background: Rectangle {
            color: Style.surface03Color
        }
    }

    FlatButton {
        objectName: "ResetCurrentViewButton"
        Layout.preferredHeight: 50
        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
        text: (Math.scI18n ? Math.scI18n.t("Сбросить текущий вид") : "Сбросить текущий вид")
        onClicked: root.scViewReset()
        background: Rectangle {
            color: Style.surface03Color
        }
    }
}
