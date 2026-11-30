import QtQuick 2.0
import Planck 1.0
import "../BrowseView/Components/BreadcrumbView/"

BreadcrumbView {
    objectName: "StreamingPlaylists"
    forceHasRowsRole: AbstractDatabaseModel.ForceFolderRole
    missingContentHint: (Math.scI18n ? Math.scI18n.t("Плейлисты не найдены") : "Плейлисты не найдены")
    popEmptyFolders: false
    property bool songEditMode: false
    focusArea: FocusAreaCollections
    isStreamingContent: true
    pControllerCurrentIndex: Planck.getProperty("/Client/Librarian/Streaming/Playlists/CurrentIndex")
    pControllerAction: Planck.getProperty("/Client/Librarian/Streaming/Playlists/OpenOrCloseCurrentIndex")
    property var interfaceController: Planck.librarianController.streamingInterfaceController
    property string currentStreamingProvider: interfaceController.selectedProviderName
    title: (Math.scI18n ? Math.scI18n.t("Коллекция") : "Коллекция")
    path: title
    initializeWhenVisible: true
    model: Planck.librarianController.streamingPlaylistsController.model

    property bool isActive
    onIsActiveChanged: {
        Planck.librarianController.streamingPlaylistsController.setActive(isActive)
    }
    onCurrentModelIndexChanged: {
        currentFocusOnHeaderSection = currentIndex == -1
        if (enabled) {
            Planck.librarianController.streamingPlaylistsController.select(
                currentModelIndex,
                isRootLevel && currentIndex < 0
            )
        }
    }
    onCurrentStreamingProviderChanged: {
        initializeWhenVisible = false
        invalidate()
    }
    Connections {
        target: Planck.librarianController.streamingPlaylistsController
        function onInvalidateUI() {
            invalidate()
        }
    }
}
