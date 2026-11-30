import QtQuick 2.15
import StateMap 1.0
import Planck 1.0

Item {
    Repeater {
        model: Planck.getProperty("/GUI/Decks/Decks").translator.entries

        Item {
            readonly property QObjProperty pStreamingQualityMismatch: Planck.getProperty(
                `/Engine/Deck${modelData}/InstantDouble/StreamingQualityMismatch`
            )

            Connections {
                target: pStreamingQualityMismatch.translator
                function onStateChanged() {
                    if (pStreamingQualityMismatch.translator.state) {
                        let messageObject = {
                            id: "StreamingQualityMissmatch",
                            type: Prompt.Warning,
                            title: (Math.scI18n ? Math.scI18n.t("Качество потока не совпадает") : "Качество потока не совпадает"),
                            message: (Math.scI18n ? Math.scI18n.t("Для мгновенного дублирования на обеих деках выберите одинаковое качество потока.") : "Для мгновенного дублирования на обеих деках выберите одинаковое качество потока."),
                            options: Prompt.Ok,
                        }
                        PlanckGUI.views.prompts.post(messageObject)
                        pStreamingQualityMismatch.translator.state = false
                    }
                }
            }
        }
    }
}
