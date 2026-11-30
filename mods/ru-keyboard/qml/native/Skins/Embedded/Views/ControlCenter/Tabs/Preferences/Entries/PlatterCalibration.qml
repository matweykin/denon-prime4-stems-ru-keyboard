import QtQuick 2.12
import Planck 1.0
import StateMap 1.0
import "Base"

PrefsConditionalEntry {
    active: Config.audio.deck.hasPlatterCalibration
    sourceComponent: PrefsButtonEntry {
        text: (Math.scI18n ? Math.scI18n.t("Чувствительность касания джога") : "Чувствительность касания джога")
        buttonText: (Math.scI18n ? Math.scI18n.t("Калибровать") : "Калибровать")
        onClicked: {
            countDownTimer.countDown = 3

            let messageObject = {
                id: "PlatterCalibration",
                type: Prompt.Info,
                message: (Math.scI18n ? Math.scI18n.t("Калибровка чувствительности касания джога") : "Калибровка чувствительности касания джога"),
                options: Prompt.NoButton,
            }
            let prompt = PlanckGUI.views.prompts.post(messageObject)
            prompt.message = Qt.binding(
                () => `Do not touch platters until calibration is finished<br/><br/>${countDownTimer.countDown}`
            )

            countDownTimer.start()
        }

        Timer {
            id: countDownTimer

            property int countDown: -1

            interval: 1000
            repeat: true
            running: countDown >= 0
            onTriggered: {
                if (countDown === 2) {
                    Planck.getProperty("/GUI/Scripted/CalibratePlatter").translator.state = true
                    Planck.getProperty("/GUI/Scripted/CalibratePlatter").translator.state = false
                }

                if (countDown === 0) {
                    PlanckGUI.views.prompts.drop("PlatterCalibration")
                }
                --countDown
            }
        }
    }
}
