import QtQuick 2.12
import EngineOS.UI.Style 1.0
import "../../Entries/Base"

PrefsButtonEntry {
    text: (Math.scI18n ? Math.scI18n.t("Сбросить настройки") : "Сбросить настройки")
    buttonText: (Math.scI18n ? Math.scI18n.t("Сброс") : "Сброс")
    onClicked: Style.resetTheme()
}
