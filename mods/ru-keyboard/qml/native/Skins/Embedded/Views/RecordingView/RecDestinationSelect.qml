import QtQuick 2.15
import Planck 1.0
import StateMap 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0

import Embedded

Item {
    property AIRFont viewNameFont: AIRFont {
        pointSizeF: 55
        family: root.robotoRegularFontLoader.name
        capitalization: Font.AllUppercase
    }

    property AIRFont viewDescriptionFont: AIRFont {
        pointSizeF: 22
        family: root.robotoRegularFontLoader.name
    }

    anchors {
        fill: parent
        topMargin: 10
        bottomMargin: 10
        rightMargin: 40
        leftMargin: 40
    }

    Flow {
        id: viewHeader
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        spacing: 30

        Text {
            id: destinationText
            text: (Math.scI18n ? Math.scI18n.t("Место сохранения") : "Место сохранения")
            color: Style.font02Color
            font: viewNameFont.font
        }

        Item {
            width: selectDeviceText.width
            height: PlanckGUI.views.isPortrait ? selectDeviceText.height : destinationText.height

            Text {
                id: selectDeviceText
                x: PlanckGUI.views.isPortrait ? 4 : 0 // visually align the S of Select with the D of Destination
                anchors.verticalCenter: parent.verticalCenter
                text: (Math.scI18n ? Math.scI18n.t("Выберите накопитель для сохранения записей") : "Выберите накопитель для сохранения записей")
                color: Style.font02Color
                font: viewDescriptionFont.font
            }
        }
    }

    DeviceList {
        id: listView
        anchors {
            top: viewHeader.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom

            topMargin: PlanckGUI.views.isPortrait ? 40 : 0
            leftMargin: PlanckGUI.views.isPortrait ? 5 : 10
            rightMargin: PlanckGUI.views.isPortrait ? 5 : 10
        }

        model: Planck.librarianController.devicesController.writeableHardwareDeviceModel
        readonly property QObjProperty pRecordingDevices: Planck.getProperty(
            "/Client/Librarian/DevicesController/RecordingDevices"
        )
        readonly property string recordingDevice: pRecordingDevices.translator.string

        delegate: DeviceListEntry {
            id: entry

            enabled: !readOnly
            backgroundColor: active ? Style.active01Color : Style.surface02Color

            foregroundColor: {
                if (active) {
                    Style.surface01Color
                } else if (!enabled) {
                    Style.icon01Color
                } else {
                    Style.icon02Color
                }
            }

            accessories: [mediaSource]

            readonly property bool active: pressed || selectTimer.running

            onClicked: {
                selectTimer.start()
            }

            // Delays the selection so that the action of selecting the drive is indicated better.
            Timer {
                id: selectTimer
                interval: 250
                repeat: false
                onTriggered: listView.pRecordingDevices.translator.string = path
            }
        }
    }

    ScrollBar {
        delegate: listView
        anchors.rightMargin: -14
    }
}
