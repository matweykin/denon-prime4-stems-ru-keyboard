import QtQuick 2.0
import Planck 1.0
import "../BrowseView/Components/BreadcrumbView/"

BreadcrumbView {
    objectName: "StreamingFiles"
    forceHasRowsRole: AbstractDatabaseModel.ForceFolderRole
    missingContentHint: (Math.scI18n ? Math.scI18n.t("Файлы не найдены") : "Файлы не найдены")
    popEmptyFolders: false
    property bool songEditMode: false
    focusArea: FocusAreaCollections
    isStreamingContent: true
    pControllerCurrentIndex: Planck.getProperty("/Client/Librarian/Streaming/Files/CurrentIndex")
    pControllerAction: Planck.getProperty("/Client/Librarian/Streaming/Files/OpenOrCloseCurrentIndex")
    property var interfaceController: Planck.librarianController.streamingInterfaceController
    property string currentStreamingProvider: interfaceController.selectedProviderName
    title: (Math.scI18n ? Math.scI18n.t("Файлы") : "Файлы")
    path: title
    initializeWhenVisible: true
    model: Planck.librarianController.streamingFilesController.model

    property bool isActive
    onIsActiveChanged: Planck.librarianController.streamingFilesController.setActive(isActive)
    onCurrentModelIndexChanged: {
        if (enabled) {
            Planck.librarianController.streamingFilesController.select(
                currentModelIndex,
                isRootLevel && currentIndex < 0
            )
        }
    }
    onCurrentStreamingProviderChanged: {
        initializeWhenVisible = false
        invalidate()
    }
}
