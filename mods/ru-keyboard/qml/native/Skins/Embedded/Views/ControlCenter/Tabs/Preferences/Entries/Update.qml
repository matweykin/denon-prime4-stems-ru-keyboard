import QtQuick 2.12
import QtQuick.Layouts 1.12
import EngineOS.UI.Style 1.0
import Planck 1.0
import "Base"

SectionWithModel {
    id: control

    headlineComponent: Version {}
    labelVisible: true
    model: root.scUpdateModel
    delegate: OnlineUpdate {
        id: onlineUpdate
        objectName: "UpdateRelease_ButtonEntry"
        text: root.scT((Math.scI18n ? Math.scI18n.t("Доступна новая версия:") : "Доступна новая версия:")) + " EngineX OS " + model.displayVersion
        buttonText: model.buttonLabel
        buttonEnabled: model.isEnabled
        buttonVisible: true
        showBusyIndicator: model.downloadProgress > 0 && model.downloadProgress < 1
        downloadProgress: model.downloadProgress
        icon.source: Qt.resolvedUrl("img/attention.png")
        icon.color: Style.systemYellow01Color
        onClicked: root.scConfirmUpdate(model.displayVersion)
    }

    PrefsEntry {
        id: noUpdate
        objectName: "UpdateAlreadyLatest_ButtonEntry"
        text: root.scUpdateText
        visible: true
    }

    onVisibleChanged: {
        if (visible) {
            PlanckGUI.views.updaterController.checkForUpdates()
            root.scCheckUpdate()
        }
    }
}
