import QtQuick 2.0
import QtQuick.VirtualKeyboard 2.3
import QtQuick.VirtualKeyboard.Styles 2.2
import QtQuick.VirtualKeyboard.Settings 2.2
import Planck 1.0

InputPanel {
    id: inputPanel
    // RU/EN Mod: session state, independent of UI language and library.
    property bool scKeyboardRussian: false
    readonly property bool isPortraitView: PlanckGUI.views.isPortrait
    y: Qt.inputMethod.visible ? parent.height - inputPanel.height : parent.height
    anchors.left: parent.left
    anchors.right: parent.right

    opacity: Qt.inputMethod.visible && !root.isQuitting ? 1.0 : 0.0

    Behavior on y {
        NumberAnimation {
            duration: 200
            easing.type: Easing.OutQuad
        }
    }
    Behavior on opacity {
        NumberAnimation {
            duration: 200
            easing.type: Easing.OutQuad
        }
    }

    Component.onCompleted: {
        VirtualKeyboardSettings.styleName = inputPanel.isPortraitView ? "EngineOSPortrait" : "EngineOS"
    }
}
