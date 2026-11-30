import QtQuick 2.12
import StateMap 1.0
import "Base"

PrefsButtonEntry {
    text: (Math.scI18n ? Math.scI18n.t("Сбросить историю воспроизведения") : "Сбросить историю воспроизведения")
    buttonText: (Math.scI18n ? Math.scI18n.t("Сброс") : "Сброс")

    readonly property QObjProperty pResetPlayedTracks: Planck.getProperty("/Client/Librarian/ResetPlayedTracks")
    onClicked: pResetPlayedTracks.translator.state = true
}
