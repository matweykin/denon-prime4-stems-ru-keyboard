import QtQuick 2.12
import StateMap 1.0
import "Base"

UberButton {
    readonly property QObjProperty pSelectDatabaseSource: Planck.getProperty("/GUI/SelectDatabaseSource")

    text: (Math.scI18n ? Math.scI18n.t("Источник") : "Источник")
    icon.source: Qt.resolvedUrl("img/icon_source.png")
    onClicked: pSelectDatabaseSource.translator.state = true
}
