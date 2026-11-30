import QtQuick 2.12
import StateMap 1.0
import Planck 1.0
import EngineOS.UI.Style 1.0
import UIKit.Elements 1.0
import UIKit.Icons 1.0
import UIKit.Compounds 1.0

StatusBarButton {
    id: cancelSearchButton
    objectName: "CancelSearchButton"

    labelText: (Math.scI18n ? Math.scI18n.t("Отмена") : "Отмена")
    labelFont: Style.fontH0

    readonly property QObjProperty pCollections: Planck.getProperty("/Client/Librarian/Collections")
    readonly property QObjProperty pSearchCollection: Planck.getProperty("/Client/Librarian/SearchCollection")
    readonly property QObjProperty pSearchBoxOpen: Planck.getProperty("/Client/Librarian/SearchBoxOpen")

    onClicked: {
        pSearchBoxOpen.translator.state = false
        pCollections.translator.string = pSearchCollection.translator.string
    }
}
