import QtQuick 2.12
import "../../Entries/Base"

PrefsButtonEntry {
    text: "Принудительно вызвать сильный сбой аудио"
    buttonText: (Math.scI18n ? Math.scI18n.t("Принудительно") : "Принудительно")
    onClicked: Planck.getProperty("/Client/TriggerAudioDropout").translator.state = true
}
