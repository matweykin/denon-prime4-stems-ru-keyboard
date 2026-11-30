import QtQuick 2.12
import Planck 1.0
import "../../Entries/Base"

PrefsConditionalEntry {
    active: Planck.isRadxa()
    sourceComponent: PrefsButtonEntry {
        text: "Запустить тестовое приложение"
        buttonText: (Math.scI18n ? Math.scI18n.t("Начать") : "Начать")
        onClicked: Planck.quit(QuitReasons.TestApp)
    }
}
