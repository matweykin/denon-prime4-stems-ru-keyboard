import QtQuick 2.12
import "../../Entries/Base"

PrefsButtonEntry {
    text: "Сбросить счётчик выделений памяти"
    buttonText: (Math.scI18n ? Math.scI18n.t("Сброс") : "Сброс")
    onClicked: Planck.getProperty("/Client/ResetAllocationMetrics").translator.state = true
}
