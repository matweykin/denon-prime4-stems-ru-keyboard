import QtQuick 2.12
import QtQuick.Layouts 1.12
import EngineOS.UI.Style 1.0
import Planck 1.0
import "Base"

SectionWithModel {
    Layout.topMargin: PrefsComponentSizes.ColumnSpacings.Wider
    label: (Math.scI18n ? Math.scI18n.t("Другие доступные обновления") : "Другие доступные обновления")
    visible: false
	model: []
    delegate: OnlineUpdate {
        readonly property string buildHash: hash.length === 0 ? "" : `(${hash})`
        text: `Engine OS ${buildType} ${displayVersion} ${buildHash}`
        buttonText: buttonLabel
        buttonEnabled: model.isEnabled
        showBusyIndicator: model.downloadProgress > 0 && model.downloadProgress < 1
        downloadProgress: model.downloadProgress
        onClicked: PlanckGUI.views.updaterController.updateOnlineForUrl(displayVersion, imageUrl)
    }

    PrefsValueEntry {
        value: (Math.scI18n ? Math.scI18n.t("Нет доступных обновлений") : "Нет доступных обновлений")
        visible: model.count > 0
    }

    onVisibleChanged: {
        if (visible) {
            return
        }
    }
}
