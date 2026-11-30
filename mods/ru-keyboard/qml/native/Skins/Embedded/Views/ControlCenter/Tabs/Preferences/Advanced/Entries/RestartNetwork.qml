import QtQuick 2.12
import "../../Entries/Base"

PrefsButtonEntry {
    text: "Перезапустить сеть"
    buttonText: (Math.scI18n ? Math.scI18n.t("Перезапустить") : "Перезапустить")
    onClicked: Planck.restartNetwork()
}
