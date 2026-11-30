import QtQuick 2.0
import EngineOS.UI.Style 1.0

Rectangle {
    id: addedHint
    objectName: "Added_Hint"
    color: Style.active01Color
    visible: opacity > 0
    opacity: 0

    property alias font: textItem.font
    property alias isAnimating: animation.running

    SequentialAnimation {
        id: animation

        PropertyAction {
            target: addedHint
            property: "opacity"
            value: 1
        }

        PauseAnimation {
            duration: 500
        }

        NumberAnimation {
            target: addedHint
            property: "opacity"
            to: 0
            duration: 750
        }

        PropertyAction {
            target: addedHint
            property: "y"
            value: -height
        }
    }

    function showAt(position) {
        y = position
        animation.restart()
    }

    Text {
        id: textItem
        anchors.centerIn: parent
        font: addedFont.font
        color: Style.font02Color
        text: (Math.scI18n ? Math.scI18n.t("Добавлено") : "Добавлено")
    }
}
