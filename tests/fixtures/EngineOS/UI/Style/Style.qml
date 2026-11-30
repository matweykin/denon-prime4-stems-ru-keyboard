pragma Singleton
import QtQuick
QtObject {
    // Desktop fixture only: geometry is the extracted EngineOS style, while
    // these palette values stand in for Engine's C++ singleton.
    readonly property font fontH0: Qt.font({ family: "Arial" })
    readonly property color surface01Color: "#111111"
    readonly property color surface03Color: "#333333"
    readonly property color surface04Color: "#444444"
    readonly property color font02Color: "#ffffff"
    readonly property color icon01Color: "#aaaaaa"
    readonly property color icon02Color: "#ffffff"
    readonly property color active02Color: "#80c342"
    readonly property color focus02Color: "#80c342"
    readonly property color keyboardAlphanumericColor: "#353535"
    readonly property color keyboardNonAlphanumericColor: "#242424"
    readonly property color systemYellow01Color: "#ffff00"
}
