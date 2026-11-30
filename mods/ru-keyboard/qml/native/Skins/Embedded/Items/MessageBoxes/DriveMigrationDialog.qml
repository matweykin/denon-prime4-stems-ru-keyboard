import QtQuick
import Planck 1.0

Item {
    readonly property string latestVersion: PlanckGUI.views.updaterController.latestOnlineVersionForDisplay

    property bool receivedCloseMigrationDialogs: false

    function onDeviceEjected(devicePath, messageObject) {
        if (devicePath != messageObject.devicePath) {
            return
        }
        PlanckGUI.views.prompts.drop(messageObject.id)
    }

    Connections {
        target: Planck.librarianController

        enabled: !PlanckGUI.views.outOfBoxUpdateScreenShowing
        function onUnsupportedDatabase(invalidDatabaseArgs) {
            let messageObject = {
                id: `UnsupportedDatabase${invalidDatabaseArgs.devicePath}`,
                title: (Math.scI18n ? Math.scI18n.t("Engine Library не поддерживается") : "Engine Library не поддерживается"),
                message: `Engine Library на накопителе «${invalidDatabaseArgs.deviceName}» не поддерживается. Обновите библиотеку через Engine DJ 3.4.0. Подробности: enginedj.com/support.`,
                options: Prompt.Ok,
                devicePath: invalidDatabaseArgs.devicePath,
            }
            PlanckGUI.views.prompts.post(messageObject)
            Planck.librarianController.devicesController.closeMigrationDialogs.connect(() =>
                PlanckGUI.views.prompts.drop(messageObject.id)
            )
            Planck.librarianController.deviceEjectedImproperlyChanged.connect(path =>
                onDeviceEjected(path, messageObject)
            )
        }
    }

    Connections {
        target: Planck.librarianController.devicesController

        enabled: !receivedCloseMigrationDialogs && !PlanckGUI.views.outOfBoxUpdateScreenShowing
        readonly property string updateMessage: "The Engine Library on %1 is unsupported. Please update your Engine Library with Engine DJ 3.4.0. \n Visit enginedj.com/support for more information"
        readonly property string newBlankDatabaseMessage: "The Engine Library on %1 is unsupported. Pressing %1 will create a new, blank Engine Library. \n
															No crates, playlists, analysis or performance data will be migrated. \n
															Tracks on the drive will be available to load to deck. Visit enginedj.com/support for more information."

        function onMigrationDialogOpened(unsupportedDatabaseArgs) {
            let messageObject = {
                id: `MigrationDialog${unsupportedDatabaseArgs.devicePath}`,
                title: (Math.scI18n ? Math.scI18n.t("Engine Library не поддерживается") : "Engine Library не поддерживается"),
                message: unsupportedDatabaseArgs.isFolderDrive
                    ? newBlankDatabaseMessage.arg(unsupportedDatabaseArgs.deviceName).arg("OK")
                    : updateMessage.arg(unsupportedDatabaseArgs.deviceName),
                options:
                    unsupportedDatabaseArgs.isFolderDrive || !unsupportedDatabaseArgs.isDriveEjectable
                        ? Prompt.Ok // AcceptRole
                        : [
                              { text: "Ignore", role: Prompt.ApplyRole },
                              { text: "Eject", role: Prompt.RejectRole },
                          ],
                devicePath: unsupportedDatabaseArgs.devicePath,
            }
            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                switch (role) {
                    case Prompt.ApplyRole:
                        Qt.callLater(() =>
                            postBlankDatabaseMessage(
                                unsupportedDatabaseArgs.devicePath,
                                unsupportedDatabaseArgs.deviceName
                            )
                        )
                        break
                    case Prompt.RejectRole:
                        Planck.librarianController.devicesController.migrationDialogClosed(
                            unsupportedDatabaseArgs.devicePath,
                            0
                        )
                        break
                    case Prompt.AcceptRole:
                        Planck.librarianController.devicesController.migrationDialogClosed(
                            unsupportedDatabaseArgs.devicePath,
                            1
                        )
                        break
                    default:
                        Planck.librarianController.devicesController.migrationDialogClosed(
                            unsupportedDatabaseArgs.devicePath,
                            -1
                        )
                }
            })
            Planck.librarianController.devicesController.closeMigrationDialogs.connect(() =>
                PlanckGUI.views.prompts.drop(messageObject.id)
            )
            Planck.librarianController.deviceEjectedImproperlyChanged.connect(path =>
                onDeviceEjected(path, messageObject)
            )
        }

        function postBlankDatabaseMessage(devicePath, deviceName) {
            let messageObject = {
                id: `MigrationDialog${devicePath}`,
                title: (Math.scI18n ? Math.scI18n.t("Engine Library не поддерживается") : "Engine Library не поддерживается"),
                message: newBlankDatabaseMessage.arg(unsupportedDatabaseArgs.deviceName).arg((Math.scI18n ? Math.scI18n.t("Игнорировать") : "Игнорировать")),
                options: [
                    { text: "Ignore", role: Prompt.ApplyRole },
                    { text: "Eject", role: Prompt.RejectRole },
                ],
                devicePath: devicePath,
            }
            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.finished.connect(role => {
                switch (role) {
                    case Prompt.ApplyRole:
                        Planck.librarianController.devicesController.migrationDialogClosed(devicePath, 1)
                        break
                    case Prompt.RejectRole:
                        Planck.librarianController.devicesController.migrationDialogClosed(devicePath, 0)
                        break
                    default:
                        Planck.librarianController.devicesController.migrationDialogClosed(devicePath, -1)
                }
            })
            Planck.librarianController.devicesController.closeMigrationDialogs.connect(() =>
                PlanckGUI.views.prompts.drop(messageObject.id)
            )
            Planck.librarianController.deviceEjectedImproperlyChanged.connect(path =>
                onDeviceEjected(path, messageObject)
            )
        }

        function onCloseMigrationDialogs() {
            receivedCloseMigrationDialogs = true
        }
    }
}
