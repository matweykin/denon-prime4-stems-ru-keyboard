import QtQuick
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import UIKit.Style
import UIKit.Elements 1.0 as Elements
import UIKit.Icons 1.0 as Icons

Rectangle {
    id: buildVersionDownloadScreen
    color: Style.surface01Color

    property bool outOfBoxUpdateActive: PlanckGUI.views.outOfBoxUpdateScreenShowing

    onOutOfBoxUpdateActiveChanged: {
        if (!outOfBoxUpdateActive) {
            done = true
        }
    }
    Component.onCompleted: {
        if (!outOfBoxUpdateActive) {
            done = true
        }
    }

    property bool done: false
    property real downloadProgress: 0

    Timer {
        id: startCheckTimer
        interval: 2000
        running: true
        repeat: false
        onTriggered: {
            PlanckGUI.views.updaterController.checkForUpdates()
        }
    }

    Connections {
        target: PlanckGUI.views.updaterController
        enabled: outOfBoxUpdateActive
        function onIsCheckingChanged() {
            if (!PlanckGUI.views.updaterController.isChecking) {
                buildVersionDownloadScreen.tryStartUpdate()
            }
        }
    }

    property bool updateStarted: false

    function tryStartUpdate() {
        if (buildVersionDownloadScreen.updateStarted) {
            return
        }

        var model = PlanckGUI.views.updaterController.releaseVersionsModel
        if (model.rowCount() === 0) {
            buildVersionDownloadScreen.done = true
        }

        var index = model.index(0, 0)
        var displayVersion = model.data(index, Qt.UserRole + 1)
        var imageUrl = model.data(index, Qt.UserRole + 2)

        if (displayVersion && imageUrl) {
            buildVersionDownloadScreen.updateStarted = true
            PlanckGUI.views.updaterController.updateOnlineForUrl(displayVersion, imageUrl)
        }
    }

    Connections {
        target: PlanckGUI.views.updaterController.onlineUpdateDownloader
        enabled: outOfBoxUpdateActive
        function onProgressChanged(progress) {
            buildVersionDownloadScreen.downloadProgress = progress
        }
        function onDownloadCompleted() {
            PlanckGUI.views.updaterController.installDownloadedUpdate()
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 16
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 104

            Loader {
                id: statusIconLoader
                anchors.centerIn: parent
                sourceComponent: checkingIconComponent
            }

            Component {
                id: checkingIconComponent
                Elements.Progress02_104x104 {}
            }

            Component {
                id: importIconComponent
                Icons.Import104x104 {}
            }

            Component {
                id: completedIconComponent
                Icons.Positive104x104 {
                    color: Style.active01Color
                }
            }
        }

        Text {
            id: titleText
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 8
            font: Style.makeFont(Style.fontDisplay.family, 48, Font.Normal)
            color: Style.font02Color
        }

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.preferredWidth: 640
            Layout.preferredHeight: 40

            Elements.ProgressBar {
                id: progressBar
                anchors.centerIn: parent
                anchors.fill: parent
                value: downloadProgress
            }
        }
    }

    states: [
        State {
            name: "checking"
            when: downloadProgress <= 0
            PropertyChanges {
                target: titleText
                text: (Math.scI18n ? Math.scI18n.t("Проверка обновлений") : "Проверка обновлений")
            }
            PropertyChanges {
                target: statusIconLoader
                sourceComponent: checkingIconComponent
            }
            PropertyChanges {
                target: progressBar
                visible: false
            }
        },
        State {
            name: "downloading"
            when: downloadProgress > 0 && downloadProgress < 1
            PropertyChanges {
                target: titleText
                text: (Math.scI18n ? Math.scI18n.t("Загрузка…") : "Загрузка…")
            }
            PropertyChanges {
                target: statusIconLoader
                sourceComponent: importIconComponent
            }
            PropertyChanges {
                target: progressBar
                visible: true
            }
        },
        State {
            name: "downloaded"
            when: downloadProgress >= 1
            PropertyChanges {
                target: titleText
                text: (Math.scI18n ? Math.scI18n.t("Загрузка завершена") : "Загрузка завершена")
            }
            PropertyChanges {
                target: statusIconLoader
                sourceComponent: completedIconComponent
            }
            PropertyChanges {
                target: progressBar
                visible: false
            }
        }
    ]
}
