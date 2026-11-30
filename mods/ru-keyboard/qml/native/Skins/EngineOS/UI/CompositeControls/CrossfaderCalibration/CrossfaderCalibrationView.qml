import QtQuick 2.15
import QtQuick.Controls 2.15 as T
import QtQuick.Layouts 1.15
import Qt5Compat.GraphicalEffects

import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0

import Planck 1.0

T.Dialog {
    id: dialog
    z: ZValues.Modal

    readonly property CrossfaderCalibrationInterface view: PlanckGUI.views.crossfaderCalibration
    visible: view.shown && planckQuickView.isComplete

    exit: Transition {
        NumberAnimation {
            property: "opacity"
            to: 0
            duration: 250
            easing.type: Easing.OutQuad
        }
    }

    onRejected: Qt.callLater(() => view.onDialogRejected())

    anchors.centerIn: parent
    width: 768
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape
    topPadding: 14
    bottomPadding: 58
    leftPadding: 64
    rightPadding: 64

    T.Overlay.modal: Rectangle {
        color: Style.opaqueBase01Color
    }

    background: Rectangle {
        color: Style.surface02Color
        border {
            width: 2
            color: Style.surface03Color
        }
        radius: 16

        RectangularGlow {
            z: -2
            opacity: 0.8
            anchors.fill: parent
            glowRadius: 35
            spread: 0.1
            color: Style.shadow01Color
        }
    }
    header: Item {
        id: headerItem
        implicitWidth: parent.width
        implicitHeight: animation.implicitHeight + headerLabel.implicitHeight + 54

        CrossfaderCalibrationAnimation {
            id: animation
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: 38
            }
        }

        LabelIcon {
            id: headerLabel
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: animation.bottom
                topMargin: 38
            }
            text: (Math.scI18n ? Math.scI18n.t("Калибровка кроссфейдера") : "Калибровка кроссфейдера")
            textColor: Style.font02Color
            font: Style.fontDisplay
            Component.onCompleted: font.pixelSize = 48
            spacing: 38
            flow: GridLayout.TopToBottom
            maximumTextWidth: dialog.width - spacing
        }
    }
    contentItem: Text {
        topPadding: 36
        Layout.preferredWidth: parent.width
        Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
        text: (Math.scI18n ? Math.scI18n.t("Плавно переместите фейдер справа налево два раза. Не нажимайте с силой в крайних положениях.") : "Плавно переместите фейдер справа налево два раза. Не нажимайте с силой в крайних положениях.")
        color: Style.font01Color
        font: Style.fontH1
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        textFormat: Text.StyledText
        visible: true
    }
}
