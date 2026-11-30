import QtQuick 2.15
import QtQuick.Layouts 1.15

import EngineOS.UI.Style 1.0
import EngineOS.UI.Controls 1.0

import Planck 1.0
import "../../Items/Base"
import "../ControlCenter/Tabs/Preferences/Entries/Base"

Overlay {
    id: dialog
    objectName: "Bluetooth_Select"
    property BluetoothSelectInterface controller: PlanckGUI.views.bluetoothSelect

    BluetoothDeviceInfoDialog {
        controller: dialog.controller.deviceInfo
        visible: dialog.controller.deviceInfo.visible
    }

    navigation: controller.navigation
    Connections {
        target: dialog.controller
        function onVisibleChanged() { if (dialog.controller.visible) root.scBtLoad() }
    }
    Component.onCompleted: root.scBtLoad()

    shown: controller.visible
    onHideRequested: controller.hide()
    onShowRequested: controller.show()

    headerComponent: OverlayHeader {
        title: (Math.scI18n ? Math.scI18n.t("Bluetooth") : "Bluetooth")
        objectName: "Bluetooth_Routing"
        titleChecked: dialog.controller.isBluetoothEnabled
        onTitleClicked: dialog.controller.toggleBluetoothEnabled()
        hint: dialog.controller.discoveryHint
        hintVisible: dialog.controller.discoveryHintVisible
        onCrossClicked: dialog.hide()
        subTitleVisible: dialog.controller.isBluetoothEnabled
        subTitleComponent: ColumnLayout {
            PrefsConditionalEntry {
                active: Config.device.hasBluetoothSendToAssignment
                sourceComponent: ListEntry {
                    implicitHeight: 72
                    text: (Math.scI18n ? Math.scI18n.t("Назначить вход") : "Назначить вход")
                    objectName: "Bluetooth_Routing_SubTitleComponent"
                    textColor: Style.font02Color
                    values: dialog.controller.availableChannels
                    currentValue: dialog.controller.currentChannel
                    onSelected: index => {
                        dialog.controller.setChannel(values[index])
                    }
                    entryWidth: narrow
                        ? PrefsComponentSizes.ListEntryButton.Smaller
                        : PrefsComponentSizes.ListEntryButton.Default
                }
            }
            PrefsConditionalEntry {
                active: Config.audio.hasBluetoothOutput && root.scBtLayers.length > 1
                sourceComponent: ListEntry {
                    implicitHeight: 72
                    text: (Math.scI18n ? Math.scI18n.t("Источник сигнала") : "Источник сигнала")
                    objectName: "Bluetooth_OutputSource"
                    textColor: Style.font02Color
                    values: root.scBtLabels(root.scBtLayers)
                    currentValue: root.scBtLabel(root.scBtLayer)
                    onSelected: index => {
                        root.scBtSet(root.scBtLayers[index])
                    }
                    entryWidth: narrow
                        ? PrefsComponentSizes.ListEntryButton.Smaller
                        : PrefsComponentSizes.ListEntryButton.Default
                }
            }
            PrefsSliderEntry {
                text: (Math.scI18n ? Math.scI18n.t("Громкость Bluetooth-устройства") : "Громкость Bluetooth-устройства")
                objectName: "Bluetooth_Volume"
                textColor: Style.font02Color
                value: pressed ? visualPosition : Planck.bluetooth.volume
                onSliderMoved: Planck.bluetooth.volume = value
                stepSize: 0.1
                snapMode: Slider.SnapAlways
                sliderValueItem: null
            }
        }
    }

    contentComponent: OverlayListContentWithNavigation {
        noContentHint: dialog.controller.noDevicesHint
        model: dialog.controller.model()
        navigation: dialog.navigation
        delegate: FlatButton {
            objectName: "BluetoothSelect_DeviceDelegate"
            width: ListView.view.width
            height: 72
            background: Rectangle {
                color: parent.pressed
                    ? Style.active01Color
                    : parent.ListView.isCurrentItem
                      ? Style.surface04Color
                      : Style.surface02Color
            }
            onClicked: {
                dialog.navigation.index = index
                dialog.controller.entryClicked(identifier)
            }

            RowLayout {
                anchors {
                    fill: parent
                    margins: 8
                    leftMargin: 20
                    rightMargin: 30
                }
                spacing: 16

                ColoredImage {
                    Layout.alignment: Qt.AlignVCenter
                    color: Style.font02Color
                    source: {
                        switch (Number(type)) {
                            case BluetoothDeviceTypes.Keyboard:
                                return Qt.resolvedUrl("img/Bluetooth_Keyboard.png")
                            case BluetoothDeviceTypes.Computer:
                                return Qt.resolvedUrl("img/Bluetooth_Computer.png")
                            case BluetoothDeviceTypes.Phone:
                                return Qt.resolvedUrl("img/Bluetooth_Phone.png")
                            case BluetoothDeviceTypes.Headset: // fallthrough as some devices aren't reporting their correct class
                            case BluetoothDeviceTypes.Headphones: // fallthrough as some devices aren't reporting their correct class
                            case BluetoothDeviceTypes.Speaker:
                                return Qt.resolvedUrl("img/Bluetooth_Speaker.png")
                            default:
                                return Qt.resolvedUrl("img/Bluetooth_Unknown.png")
                        }
                    }
                }

                Column {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true

                    Text {
                        objectName: "BluetoothSelect_DeviceDelegate_Name"
                        color: Style.font02Color
                        font: Style.fontH2
                        text: name
                    }

                    Text {
                        font: Style.fontH2
                        text: statusHint
                        color: connected ? Style.active01Color : Style.font01Color
                        visible: text !== ""
                    }
                }

                FlatButton {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 56
                    Layout.preferredHeight: 56
                    icon {
                        width: 56
                        height: 56
                        source: Qt.resolvedUrl("../img/icon_more.png")
                    }
                    background: null
                    visible: linked
                    onClicked: dialog.controller.moreClicked(identifier)
                }
            }
        }
        section {
            property: "linked"
            delegate: OverlayListContentSection {
                objectName: "BluetoothSelect_LinkedAvailableSection"
                text: section === "true" ? "Linked Devices" : "Available Devices"
            }
        }
    }
}
