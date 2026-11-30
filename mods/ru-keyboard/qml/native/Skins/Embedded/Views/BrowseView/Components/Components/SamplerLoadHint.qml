import QtQuick
import EngineOS.UI.Style

Rectangle {
    id: samplerLoadHint

    required property bool shown
    onShownChanged: {
        if (samplerLoadHint.shown) {
            sequentialAnimation.completeAnimation()
            sequentialAnimation.start()
        }
    }

    visible: false
    opacity: 0
    color: Style.active02Color

    Text {
        objectName: "SamplerLoadHint_Text"
        anchors.centerIn: parent
        text: (Math.scI18n ? Math.scI18n.t("Загрузка в Sampler") : "Загрузка в Sampler")
        color: Style.fontStaticBrightColor
        font: Style.fontTitle
    }

    SequentialAnimation {
        id: sequentialAnimation

        function completeAnimation() {
            complete()
            samplerLoadHint.visible = false
            samplerLoadHint.opacity = 0
        }

        PropertyAction {
            target: samplerLoadHint
            property: "visible"
            value: true
        }

        NumberAnimation {
            target: samplerLoadHint
            property: "opacity"
            duration: Style.animationDuration
            to: 1
        }

        PauseAnimation {
            duration: 1000
        }

        NumberAnimation {
            target: samplerLoadHint
            property: "opacity"
            duration: Style.animationDuration
            to: 0
        }

        PropertyAction {
            target: samplerLoadHint
            property: "visible"
            value: false
        }
    }
}
