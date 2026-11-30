import QtQuick 2.0
import Planck 1.0
import "../BrowseView/Components/BreadcrumbView/"

BreadcrumbView {
    objectName: "StreamingFilter"
    forceHasRowsRole: AbstractDatabaseModel.ForceFolderRole
    missingContentHint: (Math.scI18n ? Math.scI18n.t("Ничего не найдено") : "Ничего не найдено")
    verticalMissingContentHintOffset: -94
    popEmptyFolders: false
    shouldEnterCurrentItem: true
    focusArea: FocusAreaCollections
    isStreamingContent: true
    pControllerCurrentIndex: Planck.getProperty("/Client/Librarian/Streaming/SearchResult/CurrentIndex")
    pControllerAction: Planck.getProperty("/Client/Librarian/Streaming/SearchResult/OpenOrCloseCurrentIndex")
    title: (Math.scI18n ? Math.scI18n.t("Треки") : "Треки")
    path: title
    initializeWhenVisible: false
    model: Planck.librarianController.streamingFilterController.model
    onCurrentModelIndexChanged: {
        if (enabled) {
            if (currentModelIndex && currentModelIndex.model) {
                filters.filtersApplied = true
            } else {
                filters.filtersApplied = false
            }
            Planck.librarianController.streamingFilterController.select(currentModelIndex)
        }
    }

    property bool isActive: false
    onIsActiveChanged: Planck.librarianController.streamingFilterController.setActive(isActive)
    readonly property string collectionCategory: Planck.getProperty("/Client/Librarian/CollectionCategories").translator
        .string
    onCollectionCategoryChanged: pop()

    property var interfaceController: Planck.librarianController.streamingInterfaceController
    property string currentStreamingProvider: interfaceController.selectedProviderName
    onCurrentStreamingProviderChanged: {
        invalidate()
    }
}
