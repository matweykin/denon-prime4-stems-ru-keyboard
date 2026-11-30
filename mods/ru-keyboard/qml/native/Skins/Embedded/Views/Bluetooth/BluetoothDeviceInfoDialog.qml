import QtQuick
import QtQuick.Layouts
import Planck 1.0
import UIKit.Style 1.0
import UIKit.Elements.Settings 1.0 as ElementsSettings

ElementsSettings.SettingsOverlay {
    id: dialog

    required property BluetoothDeviceInfoInterface controller

    onClosed: controller.hide()
    entries: ColumnLayout {
        spacing: 0

        Repeater {
            id: repeater
            model: dialog.controller ? dialog.controller.model() : 0
            delegate: ColumnLayout {
                Layout.fillWidth: true
                spacing: 16

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredHeight: 32
                    verticalAlignment: Text.AlignVCenter
                    text: name || ""
                    color: Style.font02Color
                    font: Style.mainFont(40)
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredHeight: 22
                    verticalAlignment: Text.AlignVCenter
                    text: statusHint
                    color: connected ? Style.active01Color : Style.disabled01Color
                    font: Style.mainFont(26)
                }

                ElementsSettings.SwitchEntry {
                    id: autoConnectEntry
                    Layout.preferredHeight: 80
                    font: Style.mainFont(26)
                    visible: (linked && autoConnect !== undefined) || false
                    label: (Math.scI18n ? Math.scI18n.t("Подключаться автоматически") : "Подключаться автоматически")
                    checkedExternally: autoConnect || false
                    onClicked: dialog.controller.autoConnectClicked()
                }

                ElementsSettings.Separator {
                    visible: deviceTypeEntry.visible
                }
                ElementsSettings.ButtonsEntry {
                    id: deviceTypeEntry
                    Layout.preferredHeight: 80
                    font: Style.mainFont(26)
                    visible: dialog.controller.serviceSelectionVisible
                    label: (Math.scI18n ? Math.scI18n.t("Тип устройства") : "Тип устройства")
                    buttons: repeater.model.serviceSelection()
                    onClicked: label => dialog.controller.onServiceSelected(label)
                }

                ElementsSettings.Separator {
                    visible: linkedEntry.visible
                }
                ElementsSettings.ButtonsEntry {
                    id: linkedEntry
                    Layout.preferredHeight: 80
                    font: Style.mainFont(26)
                    visible: linked
                    label: (Math.scI18n ? Math.scI18n.t("Подключение") : "Подключение")
                    buttons: repeater.model.connectionActions()
                    onClicked: label => dialog.controller.onConnectionAction(label)
                }
            }
        }
    }

    Component.onDestruction: controller.hide()
}
