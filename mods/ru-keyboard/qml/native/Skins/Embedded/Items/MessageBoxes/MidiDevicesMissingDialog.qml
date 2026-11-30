import QtQuick 2.15
import Planck 1.0
import StateMap 1.0

Loader {
    readonly property QObjProperty pStartSystemTest: Planck.getProperty("/QmlTesting/StartSystemTest")
    readonly property bool systemTestsRunning: pStartSystemTest &&
        pStartSystemTest.translator &&
        pStartSystemTest.translator.state
    active: Planck.isRadxa() && !systemTestsRunning
    sourceComponent: Item {
        readonly property var missingDevices: Planck.getProperty("/Client/MidiDeviceControl/MissingDeviceList")
            .translator.entries
        onMissingDevicesChanged: {
            if (missingDevices.length === 0) {
                PlanckGUI.views.prompts.drop("MidiDeviceMissing")
                return
            }

            let messageObject = {
                id: "MidiDeviceMissing",
                type: Prompt.Warning,
                message: (Math.scI18n ? Math.scI18n.t("Не удалось запустить следующие устройства при включении:") : "Не удалось запустить следующие устройства при включении:"),
                options: [
                    { text: "Update FW", role: Prompt.AcceptRole },
                    { text: "Ignore", role: Prompt.RejectRole },
                ],
            }
            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.message = Qt.binding(() => missingDevices.join("<br>"))
            prompt.finished.connect(role => {
                if (role === Prompt.AcceptRole) {
                    Planck.getProperty("/Client/MidiDeviceControl/StartFirmwareUpdate").translator.state = true
                }
            })
        }
    }
}
