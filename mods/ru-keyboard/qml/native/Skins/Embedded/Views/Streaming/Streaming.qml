import QtQuick 2.0
import Planck 1.0
import StateMap 1.0
import "../BrowseView/Components/BreadcrumbView/"

BreadcrumbView {
    objectName: "Streaming"

    readonly property StreamingInterfaceController controller: Planck.librarianController.streamingInterfaceController
    readonly property bool accountSelected: controller.accountSelected

    missingContentHint: accountSelected ? (Math.scI18n ? Math.scI18n.t("Загрузка…") : "Загрузка…") : (Math.scI18n ? Math.scI18n.t("Аккаунты не найдены") : "Аккаунты не найдены")
    popEmptyFolders: false

    property bool songEditMode: false

    focusArea: FocusAreaCollections

    pControllerCurrentIndex: Planck.getProperty("/Client/Librarian/Streaming/Playlists/CurrentIndex")
    pControllerAction: Planck.getProperty("/Client/Librarian/Streaming/Playlists/OpenOrCloseCurrentIndex")

    title: (Math.scI18n ? Math.scI18n.t("Streaming") : "Streaming")
    path: title
    initializeWhenVisible: true
    model: accountSelected ? null : controller.accountsModel
    onItemClicked: {
        if (!accountSelected && visible && !songEditMode && isRootLevel) {
            controller.selectAccount(item.title)
        }
    }
}
