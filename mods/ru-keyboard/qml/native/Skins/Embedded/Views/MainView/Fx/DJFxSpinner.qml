import QtQuick 2.15
import QtQuick.Controls 2.12
import QtQuick.Layouts 1.12

import Planck 1.0
import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0

Item {
    id: spinner

    readonly property bool scMsActive: typeof root !== "undefined" && root.scFxMsController && !!root.scFxMsController(parameter)
    Binding { target: spinner; property: "isTouchable"; when: spinner.scMsActive; value: true; restoreMode: Binding.RestoreBindingOrValue }
    Binding { target: header; property: "text"; when: spinner.scMsActive; value: spinner.scMsActive && root.scT ? root.scT("Time (ms)") : "Time (ms)"; restoreMode: Binding.RestoreBindingOrValue }
    property bool active: false
    property bool showValueText: true
    property bool tempBlockValueTextUpdate: false
    property EmbeddedDJFxParameterInterface parameter
    property bool isTouchable: parameter && parameter.isTouchable
    property string label: parameter ? parameter.label : ""
    property var value: parameter ? parameter.value : ""
    property string valueText: parameter ? parameter.valueText : ""

    // If the value contains several strings set it to the width
    // of the widest string to prevent the width of the spinner
    // to jiggle when changing from one to another
    // -1 uses the implicitWidth of the value string instead
    property real preferredValueWidth: -1

    implicitWidth: layout.width
    implicitHeight: 72

    RowLayout {
        id: layout

        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        spacing: 4

        ColumnLayout {
            Layout.topMargin: 10
            Layout.bottomMargin: 10

            LabelWithLED {
                id: header
                parameter: spinner.parameter
            }

            Text {
                objectName: "DJFx_Value_Text"
                Layout.preferredWidth: spinner.preferredValueWidth >= 0 ? spinner.preferredValueWidth : implicitWidth
                Layout.fillHeight: true
                verticalAlignment: Text.AlignVCenter
                text: spinner.scMsActive ? (root.scFxTimeMs + " мс") : (parameter ? parameter.valueText : "")
                color: fxForegroundColor.foregroundColor
                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
                font: Style.fontH1

                FxForegroundColor {
                    id: fxForegroundColor
                    active: spinner.active
                    parameter: spinner.parameter
                }
            }
        }

        Loader {
            Layout.preferredWidth: 64
            Layout.preferredHeight: 64
            Layout.alignment: Qt.AlignVCenter
            active: isTouchable
            visible: active
            sourceComponent: Button {
                objectName: "DJFx_Beats_Decrease_Button"
                text: spinner.scMsActive ? "−" : ""
                onClicked: { if (!spinner.scMsActive || !root.scFxMsStep(parameter, -1)) parameter.decValue() }
                icon {
                    source: spinner.scMsActive ? "" : Qt.resolvedUrl("img/minus.png")
                    width: 32
                    height: 32
                }
                background: Rectangle {
                    radius: 3
                    color: Style.surface02Color
                }
            }
        }

        Loader {
            Layout.preferredWidth: 64
            Layout.preferredHeight: 64
            Layout.alignment: Qt.AlignVCenter
            active: isTouchable
            visible: active
            sourceComponent: Button {
                objectName: "DJFx_Beats_Increase_Button"
                text: spinner.scMsActive ? "+" : ""
                onClicked: { if (!spinner.scMsActive || !root.scFxMsStep(parameter, 1)) parameter.incValue() }
                icon {
                    source: spinner.scMsActive ? "" : Qt.resolvedUrl("img/plus.png")
                    width: 32
                    height: 32
                }
                background: Rectangle {
                    radius: 3
                    color: Style.surface02Color
                }
            }
        }
    }
}
