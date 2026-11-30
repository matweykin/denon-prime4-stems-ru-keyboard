import QtQuick 2.12
import "../../Entries/Base"

PrefsButtonEntry {
    text: "Запустить системный тест"
    buttonText: (Math.scI18n ? Math.scI18n.t("Начать") : "Начать")
    onClicked: Planck.getProperty("/QmlTesting/StartSystemTest").translator.state = true
}
