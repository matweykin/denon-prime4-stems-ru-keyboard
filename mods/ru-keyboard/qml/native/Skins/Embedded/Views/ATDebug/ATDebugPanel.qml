import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import StateMap

import EngineOS.UI.Style
import EngineOS.UI.Controls

Rectangle {
    color: Style.base01Color
    border.width: 1
    border.color: Style.systemRed01Color
    bottomLeftRadius: 2
    bottomRightRadius: 2

    readonly property QObjProperty pStartSystemTest: Planck.getProperty("/QmlTesting/StartSystemTest")
    visible: pStartSystemTest && pStartSystemTest.translator && pStartSystemTest.translator.state

    readonly property QObjProperty pPause: Planck.getProperty("/QmlTesting/Debug/Pause")
    property bool atPaused: pPause.translator && pPause.translator.state

    RowLayout {
        anchors.fill: parent

        Button {
            Layout.fillWidth: true
            Layout.fillHeight: true
            font.pixelSize: 11
            text: atPaused ? "ДАЛЕЕ" : "ПАУЗА"
            onClicked: pPause.translator.state = !pPause.translator.state
        }

        Button {
            Layout.fillWidth: true
            Layout.fillHeight: true
            font.pixelSize: 11
            text: "ПРЕВЫШЕНИЕ"
            enabled: atPaused
            onClicked: pStepOver.translator.state = true
            readonly property QObjProperty pStepOver: Planck.getProperty("/QmlTesting/Debug/StepOver")
        }

        Button {
            Layout.fillWidth: true
            Layout.fillHeight: true
            font.pixelSize: 11
            text: "НА"
            enabled: atPaused
            onClicked: pStepInto.translator.state = true
            readonly property QObjProperty pStepInto: Planck.getProperty("/QmlTesting/Debug/StepInto")
        }

        Button {
            Layout.fillWidth: true
            Layout.fillHeight: true
            font.pixelSize: 11
            text: "ВЫХОД"
            enabled: atPaused
            onClicked: pStepOut.translator.state = true
            readonly property QObjProperty pStepOut: Planck.getProperty("/QmlTesting/Debug/StepOut")
        }

        Button {
            Layout.fillWidth: true
            Layout.fillHeight: true
            font.pixelSize: 11
            text: (Math.scI18n ? Math.scI18n.t("МЕДЛЕННО") : "МЕДЛЕННО")
            checkedColor: Style.active01Color
            checked: pSlowMode.translator && pSlowMode.translator.state
            onClicked: pSlowMode.translator.state = !pSlowMode.translator.state
            readonly property QObjProperty pSlowMode: Planck.getProperty("/QmlTesting/Debug/SlowMode")
        }
    }
}
