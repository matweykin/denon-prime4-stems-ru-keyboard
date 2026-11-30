import QtQuick
import "../../../../../Items/MessageBoxes/"
import "Base"

PrefsButtonEntry {
    buttonText: (Math.scI18n ? Math.scI18n.t("Правовая информация") : "Правовая информация")
    onClicked: licensesBoxDialog.visible = true

    LicensesBoxDialog {
        id: licensesBoxDialog
    }
}
