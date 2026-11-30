import QtQuick 2.15
import Planck 1.0
import StateMap 1.0

Loader {
    active: root.useFakeAC ? root.fakeAC.hasBattery : Planck.powerStatusControl.hasBattery
    sourceComponent: Item {
        property var warningLevels: [10, 20]
        property int shutdownPercent: 1
        property int shutdownTimeMs: 3000

        property int previousPercent: -1

        readonly property real batteryPower: root.useFakeAC
            ? root.fakeAC.batteryPower
            : Planck.powerStatusControl.batteryPower
        readonly property int batteryPercent: Math.round(batteryPower * 100)
        onBatteryPercentChanged: {
            if (isOnAcPowerSource) {
                return
            }
            if (batteryPercent <= shutdownPercent) {
                if (!shutDownTimer.running) {
                    shutDownTimer.start()
                }
            } else {
                if (shutDownTimer.running) {
                    shutDownTimer.stop()
                }
            }

            for (let i in warningLevels) {
                let warningLevel = warningLevels[i]
                if (previousPercent > warningLevel && batteryPercent <= warningLevel) {
                    showWarning()
                }
            }
            previousPercent = batteryPercent
        }

        readonly property bool isOnAcPowerSource: Planck.powerStatusControl.isOnAcPowerSource
        onIsOnAcPowerSourceChanged: {
            if (!isOnAcPowerSource) {
                if (batteryPercent <= Math.max.apply(Math, warningLevels)) {
                    showWarning()
                }
            } else {
                shutDownTimer.stop()
                dismissWarning()
            }
        }

        function showWarning() {
            let messageObject = {
                id: "LowBatteryWarning",
                type: Prompt.Warning,
                title: (Math.scI18n ? Math.scI18n.t("Низкий заряд батареи") : "Низкий заряд батареи"),
                message: `${Config.product.name} скоро выключится, если не подключить питание.`,
                options: Prompt.Ok,
            }
            PlanckGUI.views.prompts.post(messageObject)
        }

        function dismissWarning() {
            PlanckGUI.views.prompts.drop("LowBatteryWarning")
        }

        Timer {
            id: shutDownTimer
            repeat: false
            interval: shutdownTimeMs
            running: false
            onTriggered: {
                Planck.writeToFile("/tmp/jp07-bypass-quit-filter", "")
                console.log("BATTERY INDICATED COMPLETE DRAIN; SHUT DOWN")
                Planck.getProperty("/Client/Quit").translator.state = true
            }
        }
    }
}
