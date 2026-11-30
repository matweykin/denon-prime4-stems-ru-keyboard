import QtQuick 2.15
import QtQuick.Controls 2.12
import Planck 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0
import "../../../../../Items"

Item {
    id: loadPreferenceDialog

    signal loadPreferences()
    property bool scCopyIncludeAvailable: false
    property bool scCopyInclude: true

    property string messageText
    property string subMessageText

    property QObjProperty pShow
    property bool suppress: false
    readonly property bool pQuitting: Planck.getProperty("/Client/Quit").translator.state

    Component {
        id: subItem

        Column {
            spacing: 12
            Row {
            spacing: 20

            ColoredImage {
                anchors.verticalCenter: parent.verticalCenter
                height: 60
                width: 60
                source: Qt.resolvedUrl("img/icon_usbPref.png")
                color: Style.icon02Color
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: loadPreferenceDialog.subMessageText
                color: Style.font01Color
                font: Style.fontH2
            }
            }
            CheckBox {
                visible: loadPreferenceDialog.scCopyIncludeAvailable
                text: root.scT((Math.scI18n ? Math.scI18n.t("Включить настройки EngineX") : "Включить настройки EngineX"))
                checked: loadPreferenceDialog.scCopyInclude
                onToggled: loadPreferenceDialog.scCopyInclude = checked
            }
        }
    }

    readonly property bool show: !suppress && pShow && pShow.translator && pShow.translator.state
    onShowChanged: {
        if (show && !pQuitting) {
            if (typeof root !== "undefined" && root && root.scCopyUSBPrompt) {
                root.scCopyUSBPrompt(loadPreferenceDialog, pShow, pFinshedLoadingProfile, function() { loadPreferences() }, subItem)
                return
            }
            let messageObject = {
                id: "LoadPreferencesDialog",
                title: messageText,
                options: Prompt.No | Prompt.Yes,
            }
            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.extras = subItem
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    loadPreferences()
                }

                pShow.translator.state = false
                pFinshedLoadingProfile.translator.state = true
            })
        }
    }

    readonly property QObjProperty pFinshedLoadingProfile: Planck.getProperty("/GUI/FinshedLoadingProfile")
    Connections {
        target: pFinshedLoadingProfile.translator
        function onStateChanged() {
            if (pFinshedLoadingProfile.translator.state) {
                Planck.getProperty("/GUI/SelectDatabaseSource").translator.state = false
                pFinshedLoadingProfile.translator.state = false
            }
        }
    }
}
