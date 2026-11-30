import QtQuick 2.9
import StateMap 1.0
import QtQuick.Controls 2.12
import EngineOS.UI.Style 1.0

Item {
    id: powerLossIndicator

    readonly property bool powerFailed: Planck.powerStatusControl.powerFailed

    anchors.fill: parent
    visible: powerFailed

    Timer {
        running: powerFailed
        interval: 350
        repeat: true
        onTriggered: {
            if (powerOutRect.border.color == Style.error01Color) {
                powerOutRect.border.color = Style.icon02Color
            } else {
                powerOutRect.border.color = Style.error01Color
            }
        }
    }

    Rectangle {
        id: powerOutRect
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: 200
        height: 200
        radius: 20
        color: Style.surface02Color
        border {
            width: 10
            color: Style.error01Color
        }
        Item {
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: parent.left
                right: parent.right
                bottomMargin: 20
            }
            Image {
                source: Qt.resolvedUrl("img/icon_powerloss.png")
                anchors.centerIn: parent

                Image {
                    id: fader
                    source: Qt.resolvedUrl("img/icon_powerloss.png")
                    anchors.centerIn: parent

                    SequentialAnimation {
                        running: powerLossIndicator.powerFailed
                        loops: Animation.Infinite

                        ParallelAnimation {
                            NumberAnimation {
                                target: fader
                                property: "opacity"
                                duration: 500
                                easing.type: Easing.InOutQuad
                                from: 1.0
                                to: 0.0
                            }

                            NumberAnimation {
                                target: fader
                                property: "scale"
                                duration: 500
                                easing.type: Easing.InOutQuad
                                from: 1.0
                                to: 2.0
                            }
                        }

                        PauseAnimation {
                            duration: 200
                        }
                    }
                }
            }
        }
        Text {
            text: (Math.scI18n ? Math.scI18n.t("СБОЙ ПИТАНИЯ") : "СБОЙ ПИТАНИЯ")
            color: Style.font02Color
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 30
            font: Style.fontH0Medium
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
