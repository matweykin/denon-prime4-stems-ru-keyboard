import QtQuick 2.9
import Planck 1.0
import airQuick 1.0
import StateMap 1.0

import Embedded

TrackList {
    id: trackList

    width: 372
    height: 300
    collectionController: Planck.librarianController.currentCollectionController
    model: collectionController.collectionModel
    hasSearch: false
    hasFilter: false
    isFileSystemList: currentCollection === CollectionNameFiles
    isHybridModeSource: currentCollection === CollectionNameRemoteHostScreenPlaylists
    showFileNamesOnly: (currentCollection === CollectionNameFiles || alwaysShowFileNamesOnly) &&
        currentCollectionCategory === CollectionCategoryPlanck

    readonly property QObjProperty pCurrentCollection: Planck.getProperty("/Client/Librarian/Collections")
    readonly property string currentCollection: pCurrentCollection && pCurrentCollection.translator
        ? pCurrentCollection.translator.string
        : ""
    readonly property QObjProperty pActiveDecks: Planck.getProperty("/GUI/Decks/ActiveDecks")
    readonly property var activeDecks: pActiveDecks && pActiveDecks.translator ? pActiveDecks.translator.entries : []
    readonly property bool alwaysShowFileNamesOnly: Planck.getProperty(
        "/Client/Preferences/Profile/Application/DisplayFileName"
    ).translator.state
    readonly property string currentCollectionCategory: Planck.getProperty("/Client/Librarian/CollectionCategories")
        .translator.string
    onAlwaysShowFileNamesOnlyChanged: {
        Planck.librarianController.collectionController.sortColumn("bpm", Qt.AscendingOrder, false)
    }

    pCurrentIndex: Planck.getProperty("/Client/Librarian/%1/CurrentIndex".arg(collectionController.who()))
    showTrackNumber: collectionController.isCurrentCollectionHistorylist &&
        currentCollection != CollectionNamePreparelist
    missingContentHint: (Math.scI18n ? Math.scI18n.t("Треки не найдены") : "Треки не найдены")
}
