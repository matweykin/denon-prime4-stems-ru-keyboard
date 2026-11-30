import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0
import Planck 1.0

import "../MainView/Fx"

Rectangle {
    id: touchFxViewLowerBar

    implicitWidth: 300
    implicitHeight: 72

    color: Style.surface01Color

    property int buttonWidth: 140

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Button {
            Layout.minimumWidth: 190
            Layout.maximumWidth: 190

            Layout.fillHeight: true
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            topPadding: 10
            bottomPadding: 10
            onClicked: popup.visible = true

            contentItem: DJFxTextParameter {
                objectName: "TouchFxComboBox"
                headerText: "FX Select"
                headerColor: Style.font01Color
                text: PlanckGUI.views.touchFxView.loadedEffectName
                textColor: Style.font02Color

                DJFxSelectCarousel {
                    id: popup
                    objectName: "TouchFxComboBoxPopup"
                    model: PlanckGUI.views.touchFxView.fxList
                    index: model.indexOf(PlanckGUI.views.touchFxView.loadedEffectName)
                    onAccepted: result => {
                        popup.visible = false
                        PlanckGUI.views.touchFxView.selectEffect(result)
                    }
                    onRejected: popup.visible = false
                }
            }
        }

        Item {
            Layout.fillWidth: true
        }

        FxParameters {
            Layout.fillWidth: true
            model: PlanckGUI.views.touchFxView.parameters
            focused: PlanckGUI.views.touchFxView.showDot
            indicator: "0"
        }

        FlatButton {
            id: muteButton
            objectName: "Mute"
            Layout.fillHeight: true
            Layout.preferredWidth: buttonWidth
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            topInset: 10
            bottomInset: 10

            text: (Math.scI18n ? Math.scI18n.t("БЕЗ ЗВУКА") : "БЕЗ ЗВУКА")
            visible: (Config.device.isPlayer || (typeof root !== "undefined" && root && root.scIsPlayerBoard) || ["JP07", "JP08", "JP13", "JP14"].indexOf(Config.device.name) >= 0) && PlanckGUI.views.touchFxView.hasMute

            onDownChanged: PlanckGUI.views.touchFxView.mutePressed = down

            background: Rectangle {
                color: muteButton.down ? Style.active01Color : Style.surface02Color
                Behavior on color {
                    ColorAnimation {
                        duration: Style.colorAnimationDuration
                    }
                }
            }
            icon.color: down ? Style.surface01Color : Style.icon01Color
        }

        FlatButton {
            id: latchButton
            objectName: "Latch"
            Layout.fillHeight: true
            Layout.preferredWidth: buttonWidth
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            topInset: 10
            bottomInset: 10

            text: (Math.scI18n ? Math.scI18n.t("ФИКСАЦИЯ") : "ФИКСАЦИЯ")
            checked: PlanckGUI.views.touchFxView.latched
            onClicked: PlanckGUI.views.touchFxView.latched = !PlanckGUI.views.touchFxView.latched

            background: Rectangle {
                color: latchButton.checked ? Style.active01Color : Style.surface02Color
                Behavior on color {
                    ColorAnimation {
                        duration: Style.colorAnimationDuration
                    }
                }
            }
            icon.color: {
                if (down) {
                    Style.active02Color
                } else if (checked) {
                    Style.surface01Color
                } else {
                    upColor
                }
            }
        }
    }
}
