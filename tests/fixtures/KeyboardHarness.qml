import QtQuick
import QtQuick.Window
import QtQuick.VirtualKeyboard
import QtQuick.VirtualKeyboard.Settings
Window {
    id: root
    objectName: "test-window"
    width: 1280; height: 800
    visible: true
    color: "#101010"
    property bool isQuitting: false
    property int acceptedCount: 0
    property alias query: search.text
    property alias hints: search.inputMethodHints
    property alias input: search
    property alias panelItem: panel.item
    Text {
        x: 32; y: 30
        text: "EngineX • RU / EN keyboard — desktop test"
        color: "#aaaaaa"; font.pixelSize: 20
    }
    Rectangle {
        x: 32; y: 80; width: parent.width - 64; height: 72
        color: "#252525"; radius: 4
        TextInput {
            id: search
            objectName: "search-input"
            anchors.fill: parent; anchors.margins: 16
            font.pixelSize: 30; color: "white"; focus: true
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            onAccepted: root.acceptedCount++
        }
    }
    Loader {
        id: panel
        anchors.fill: parent
        source: "qrc:/Skins/Embedded/Items/Keyboard.qml"
    }
    Component.onCompleted: {
        VirtualKeyboardSettings.layoutPath = "qrc:/QtQuick/VirtualKeyboard/content/layouts/EngineOS"
        search.forceActiveFocus()
        Qt.inputMethod.show()
    }
}
