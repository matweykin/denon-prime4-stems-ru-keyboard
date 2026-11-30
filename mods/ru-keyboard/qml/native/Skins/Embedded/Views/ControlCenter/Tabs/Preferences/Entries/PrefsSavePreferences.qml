import QtQuick
import StateMap 1.0
import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0

FlatButton {
    id: control
    readonly property QObjProperty pSavePreferences: Planck.getProperty(
        "/Client/Preferences/Profile/SaveApplicationProfile"
    )

    property bool showSaved: false

    objectName: "SaveToMyDriveButton"
    implicitHeight: 40
    implicitWidth: Math.max(metrics.advanceWidth("Saved"), metrics.advanceWidth("Save to my drive")) + 60

    text: showSaved ? (Math.scI18n ? Math.scI18n.t("Сохранено") : "Сохранено") : (Math.scI18n ? Math.scI18n.t("Сохранить на накопитель") : "Сохранить на накопитель")
    icon.source: Qt.resolvedUrl("img/icon_save.png")
    onClicked: { root.scCopySaveDrive = root.scCopyCurrentDrive(); pSavePreferences.translator.state = true }

    background: Rectangle {
        color: Style.surface03Color
    }

    FontMetrics {
        id: metrics
        font: control.font
    }

    Connections {
        target: pSavePreferences.translator
        function onStateChanged() {
            if (!savedFlash.running && pSavePreferences.translator && !pSavePreferences.translator.state) {
                savedFlash.restart()
                root.scCopyExportDrive()
            }
        }
    }

    SequentialAnimation {
        id: savedFlash
        running: false
        PropertyAction {
            target: control
            property: "showSaved"
            value: true
        }
        PauseAnimation {
            duration: 2000
        }
        PropertyAction {
            target: control
            property: "showSaved"
            value: false
        }
    }

    LoadPreferencesDialog {
        property QObjProperty pLoad: Planck.getProperty("/Client/Preferences/Profile/LoadApplicationProfile")

        readonly property QObjProperty pCurrentDeviceName: Planck.getProperty(
            "/Client/Librarian/DevicesController/CurrentDeviceName"
        )
        readonly property string currentDeviceName: pCurrentDeviceName && pCurrentDeviceName.translator
            ? pCurrentDeviceName.translator.string
            : ""

        readonly property bool devicesConnected: Planck.librarianController.devicesController.deviceModelCountObserver
                .count > 0

        pShow: Planck.getProperty("/Client/Preferences/Profile/ShowLoadDialog")
        suppress: !!(PlanckGUI.views.storageMode.overlayVisible || PlanckGUI.views.outOfBoxUpdateScreenShowing)
        messageText: (Math.scI18n ? Math.scI18n.t("Загрузить профиль накопителя на устройство?") : "Загрузить профиль накопителя на устройство?")
        subMessageText: devicesConnected ? currentDeviceName : "--"
        onLoadPreferences: if (pLoad && pLoad.translator) pLoad.translator.state = true
    }
}
