import QtQuick 2.0
import QtQml 2.7
import Planck 1.0
import airQuick 1.0
import "BreadcrumbView"

BreadcrumbView {
    id: view
    objectName: "History"
    missingContentHint: (Math.scI18n ? Math.scI18n.t("История пуста") : "История пуста")
    editMode: songEditMode
    property bool songEditMode: false
    property var controller: Planck.librarianController.historylistsController
    defaultSubIndex: -1
    childRowCountRole: ListsModel.TrackCountRole
    extendRootLevelClickArea: true
    showTrackCounts: false
    showSublistCounts: true
    disableSwipeAtRootLevel: true
    focusArea: FocusAreaCollections
    pControllerCurrentIndex: Planck.getProperty("/Client/Librarian/HistorylistsController/CurrentIndex")
    pControllerAction: Planck.getProperty("/Client/Librarian/HistorylistsController/OpenOrCloseCurrentIndex")
    fetchingContent: false
    isEditingSource: Planck.getProperty("/Client/Librarian/SongEditCollection").translator.string === "History"
    model: Planck.librarianController.devicesController.selectedDeviceHistorylistsModel
    rootModelIndex: Planck.librarianController.devicesController.selectedDeviceHistorylistsRootModelIndex

    onSwipedLeft: index => {
        controller.removeList(index)
    }

    onSongEditModeChanged: {
        if (visible && !songEditMode) {
            controller.reselectCurrentSelection()
        }
    }

    title: "History"
    path: Planck.getProperty("/Client/Librarian/DevicesController/CurrentDeviceName").translator.string
    onCurrentModelIndexChanged: {
        if (enabled && currentModelIndex) {
            controller.select(currentModelIndex)
        }
    }
}
