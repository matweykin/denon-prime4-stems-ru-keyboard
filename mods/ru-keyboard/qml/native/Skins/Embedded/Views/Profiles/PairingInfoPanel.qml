import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import Qt5Compat.GraphicalEffects

import EngineOS.UI.Style 1.0
import EngineOS.UI.Controls 1.0
import "../../Items"

Control {
    id: pairingInfoPanel
    objectName: "pairingInfoPanel"

    property string activationLink: ""
    property string userCode: ""
    property string qrCode: ""
    property var timeLeft: -1
    property int timeLeftCountdownCounter: 0
    property bool bland: false

    onTimeLeftChanged: {
        if (timeLeft > 0) {
            timeLeftCountdownCounter = timeLeft
            timerDisplay.restart()
        }
    }

    Timer {
        id: timerDisplay
        interval: 1000
        repeat: true
        onTriggered: {
            timeLeftCountdownCounter = timeLeftCountdownCounter - 1
            if (timeLeftCountdownCounter <= 0) stop()
        }
    }

    contentItem: ColumnLayout {
        spacing: 8

        Item {
            Layout.alignment: Qt.AlignHCenter | Qt.AlignTop
            Layout.preferredWidth: 240
            Layout.preferredHeight: 240

            Rectangle {
                id: rect
                width: 240
                height: 240
                radius: 39

                LinearGradient {
                    anchors.fill: rect
                    source: rect
                    start: Qt.point(0, 0)
                    end: Qt.point(rect.width, rect.height)
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: bland ? Style.icon02Color : Style.qrCodeGradientStartColor
                        }
                        GradientStop {
                            position: 1.0
                            color: bland ? Style.icon02Color : Style.qrCodeGradientEndColor
                        }
                    }
                }
            }

            ColoredImage {
                id: qrCodeImage
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenter: parent.horizontalCenter
                source: pairingInfoPanel.qrCode
                height: 165
                width: 165
                color: bland ? Style.fontInverted02Color : Style.qrCodeColor
            }

            ColoredImage {
                id: engineIcon
                anchors.verticalCenter: parent.verticalCenter
                anchors.horizontalCenter: parent.horizontalCenter
                source: Qt.resolvedUrl("../../img/icon-engine/icon-engine@2x.png")
                height: 70
                width: 70
                color: bland ? Style.fontInverted02Color : Style.qrCodeColor
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Label {
                text: (Math.scI18n ? Math.scI18n.t("Или перейдите по адресу") : "Или перейдите по адресу")
                font: Style.fontH1
                color: Style.font01Color
            }
            Label {
                text: pairingInfoPanel.activationLink
                font: Style.fontH1
                color: Style.font02Color
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 43
            Label {
                text: "и введите:"
                font: Style.fontH1
                color: Style.font01Color
            }
            Label {
                objectName: "userCode"
                text: pairingInfoPanel.userCode
                font: Style.fontH1
                color: Style.font02Color
            }
        }

        Label {
            objectName: "timeLeftCountdown"
            Layout.alignment: Qt.AlignHCenter | Qt.AlignBottom
            text: pairingInfoPanel.timeLeftCountdownCounter + " s"
            font: Style.fontH4
            color: Style.font02Color
        }
    }
}
