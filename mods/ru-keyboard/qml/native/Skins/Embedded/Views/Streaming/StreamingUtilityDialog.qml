import QtQuick
import QtQuick.Layouts
import Planck 1.0
import UIKit.Style 1.0
import UIKit.Icons 1.0 as Icons
import UIKit.Elements 1.0 as Elements
import UIKit.Elements.Settings 1.0 as ElementsSettings

ElementsSettings.SettingsOverlay {
    id: dialog
    objectName: "StreamingUtility"

    readonly property StreamingProviderInterface provider: Planck.librarianController.streamingInterfaceController
        .selectedProvider

    Connections {
        target: Planck.librarianController.streamingInterfaceController

        function onShowUtility() {
            fetchQualities()
            dialog.open()
        }

        function onHideUtility() {
            dialog.close()
        }

        function onLoggedOut() {
            dialog.close()
        }
    }

    function fetchQualities() {
        if (provider) {
            provider.fetchQualities()
        }
    }

    entries: ColumnLayout {
        spacing: 8

        Icons.ColoredImage {
            objectName: "Streaming_Utility_Logo"
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: root.scScope && root.scScope !== "tidal" ? 96 : -1
            Layout.preferredHeight: root.scScope && root.scScope !== "tidal" ? 96 : -1
            useOriginal: !!(root.scScope && root.scScope !== "tidal")
            color: Style.icon01Color
            source: dialog.provider ? (root.scScope && root.scScope !== "tidal" ? root.scIcon(root.scScope) : "qrc:/streaming/%1/Logo_Horizontal.png".arg(dialog.provider.providerType)) : ""
        }

        Item {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 16
        }

        Repeater {
            model: dialog.provider
                ? dialog.provider.configurationOptions === ""
                    ? 0
                    : JSON.parse(dialog.provider.configurationOptions)
                : 0

            ColumnLayout {
                spacing: 8
                Layout.fillWidth: true
                required property var modelData

                Elements.DropDownMenu {
                    id: dropDownMenu
                    objectName: "StreamingUtilitySelector"
                    selectedInput: modelData.selectedLabel
                    onOptionSelected: optionIndex => {
                        Planck.librarianController.streamingInterfaceController.setAccountConfigurationOption(
                            modelData.name,
                            options.get(optionIndex).value
                        )
                    }
                    options: ListModel {}
                    doneButton: null
                }

                ElementsSettings.ButtonsEntry {
                    objectName: "StreamingUtilityEntry"
                    Layout.fillWidth: true
                    label: modelData.label
                    buttons: [modelData.selectedLabel]
                    onClicked: label => {
                        if (modelData.choices) {
                            dropDownMenu.options.clear()
                            modelData.choices.forEach(choice => {
                                dropDownMenu.options.append({
                                    optionName: choice.label,
                                    value: choice.value,
                                })
                            })
                            dropDownMenu.visible = true
                        } else {
                            Planck.librarianController.streamingInterfaceController.setAccountConfigurationOption(
                                modelData.name,
                                "triggered"
                            )
                        }
                    }
                }
                ElementsSettings.Separator {}
            }
        }

        ElementsSettings.ButtonsEntry {
            objectName: "ClearDataEntry"
            label: (Math.scI18n ? Math.scI18n.t("Удалить данные волновой формы, Cue и Loop") : "Удалить данные волновой формы, Cue и Loop")
            buttons: ["Clear"]
            onClicked: label => Planck.librarianController.streamingInterfaceController.displayClearDatabase()
        }
        ElementsSettings.Separator {}

        ElementsSettings.ButtonsEntry {
            objectName: "AccountEntry"
            label: (Math.scI18n ? Math.scI18n.t("Учётная запись") : "Учётная запись")
            buttons: ["Log out"]
            onClicked: label => {
                Planck.getProperty("/Client/Librarian/Streaming/LogoutSpinner").translator.state = true
                Planck.librarianController.streamingInterfaceController.displayLogout(dialog.provider)
            }
            attachment: Elements.BusyIndicator {
                running: Planck.getProperty("/Client/Librarian/Streaming/LogoutSpinner").translator.state
                visible: running
            }
        }
        ElementsSettings.Separator {
            visible: authorizeForOfflineEntry.visible
        }
        OfflineLibraryAuthorizationEntry {
            id: authorizeForOfflineEntry
            provider: dialog.provider
            visible: dialog && dialog.provider && dialog.provider.supportsOfflineLibrary
        }
    }
    Component.onCompleted: dialog.fetchQualities()
}
