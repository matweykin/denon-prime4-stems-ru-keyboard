import QtQuick
import QtQuick.Layouts
import UIKit.Style
import UIKit.Icons 1.0 as Icons
import UIKit.Elements 1.0 as Elements
import UIKit.Elements.Settings 1.0 as ElementsSettings
import StateMap
import Planck

ElementsSettings.SettingsOverlay {
    id: dialog
    objectName: "CloudUtility"

    property string providerName

    readonly property CloudServiceProvider provider: Planck.librarianController.streamingCloudController.getCloudServiceProviderPtr(
        providerName
    )

    readonly property QObjProperty pDriveReady: provider
        ? Planck.getProperty("/Client/Librarian/CloudServiceProviders/%1/DriveReady".arg(provider.name))
        : null
    readonly property bool driveReady: pDriveReady ? pDriveReady.translator.state : false

    readonly property QObjProperty pCheckingDrive: provider
        ? Planck.getProperty("/Client/Librarian/CloudServiceProviders/%1/IsCheckingDrive".arg(provider.name))
        : null
    readonly property bool checkingDrive: pCheckingDrive && pCheckingDrive.translator && pCheckingDrive.translator.state

    Connections {
        target: Planck.librarianController.streamingCloudController
        function onShowCloudUtility(providerName) {
            dialog.providerName = providerName
            dialog.open()
        }
    }

    Connections {
        target: Planck.librarianController.streamingInterfaceController
        function onHideUtility() {
            dialog.close()
        }
        function onLoggedOut() {
            dialog.close()
        }
    }

    entries: ColumnLayout {
        spacing: 8

        Icons.ColoredImage {
            Layout.alignment: Qt.AlignHCenter
            color: Style.icon01Color
            source: dialog.provider ? "qrc:/streaming/%1/Logo_Horizontal.png".arg(dialog.provider.providerType) : ""
        }

        Item {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 16
        }

        ElementsSettings.ButtonsEntry {
            objectName: "CloudUtilityUpdateToLatestEntry"
            Layout.fillWidth: true
            visible: dialog.driveReady
            label: (Math.scI18n ? Math.scI18n.t("Обновить базу данных") : "Обновить базу данных")
            buttons: ["Fetch"]
            onClicked: label => {
                Planck.getProperty("/Client/Librarian/Streaming/UpdateSpinner").translator.state = true
                Planck.librarianController.streamingCloudController.checkCloudDbLatest(
                    dialog.provider.name,
                    provider.folderDrivePath()
                )
            }
            attachment: Elements.BusyIndicator {
                running: Planck.getProperty("/Client/Librarian/Streaming/UpdateSpinner").translator.state
                visible: running
            }
        }
        ElementsSettings.Separator {}

        ElementsSettings.ButtonsEntry {
            objectName: "CloudUtilityChangeStorageDevice"
            Layout.fillWidth: true
            visible: !dialog.checkingDrive
            label: (Math.scI18n ? Math.scI18n.t("Сменить накопитель") : "Сменить накопитель")
            buttons: ["Select"]
            onClicked: label => {
                dialog.close()
                Planck.getProperty("/GUI/SelectedCloudProvider").translator.string = provider.name
                Planck.getProperty("/GUI/SelectCloudStorage").translator.state = true
            }
        }
        ElementsSettings.Separator {}

        ElementsSettings.ButtonsEntry {
            objectName: "CloudUtilityDeleteLocalContent"
            Layout.fillWidth: true
            visible: dialog.driveReady
            label: (Math.scI18n ? Math.scI18n.t("Удалить локальные данные") : "Удалить локальные данные")
            buttons: ["Clear"]
            onClicked: label => {
                Planck.getProperty("/Client/Librarian/Streaming/ClearSpinner").translator.state = true
                Planck.librarianController.streamingCloudController.showCloudRemoveDatabase(dialog.provider.name)
            }
            attachment: Elements.BusyIndicator {
                running: Planck.getProperty("/Client/Librarian/Streaming/ClearSpinner").translator.state
                visible: running
            }
        }
        ElementsSettings.Separator {}

        ElementsSettings.ButtonsEntry {
            objectName: "CloudUtilityAccount"
            Layout.fillWidth: true
            id: scAccount
            readonly property bool scLoggedOut: !!dialog.provider && dialog.provider.loggedIn === false
            label: (Math.scI18n ? Math.scI18n.t("Учётная запись") : "Учётная запись")
            buttons: [scLoggedOut ? "Log In" : "Log Out"]
            onClicked: label => {
                const service = dialog.provider
                if (!service) return
                const controller = Planck.librarianController.streamingInterfaceController
                if (scLoggedOut) {
                    dialog.close()
                    controller.showAddAccountDialog(service)
                } else {
                    Planck.getProperty("/Client/Librarian/Streaming/LogoutSpinner").translator.state = true
                    controller.displayLogout(service)
                }
            }
            attachment: Elements.BusyIndicator {
                running: !scAccount.scLoggedOut && Planck.getProperty("/Client/Librarian/Streaming/LogoutSpinner").translator.state
                visible: running
            }
        }
        ElementsSettings.Separator {}
    }
}
