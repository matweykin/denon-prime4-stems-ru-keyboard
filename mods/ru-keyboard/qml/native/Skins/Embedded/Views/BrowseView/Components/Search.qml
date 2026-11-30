import QtQuick 2.0
import airQuick 1.0
import StateMap 1.0

import EngineOS.UI.Style 1.0
import UIKit.Elements 1.0
import UIKit.Icons 1.0 as Icons

import Common
import "../../../Items"
import "../../../Items/EmbeddedTextInput"

FocusScope {
    id: search

    property bool hasResults: false
    property bool resultsPending: false
    property alias hasSearchRefineMenu: refineIconMouseArea.visible
    property alias placeholderText: searchField.placeholderText
    property alias searchClearButtonPadding: searchField.clearButtonPadding

    property QObjProperty pSearchString: Planck.getProperty("/Client/Librarian/Collection/Search")
    property string searchString: pSearchString && pSearchString.translator ? pSearchString.translator.string : ""

    property QObjProperty pSearchAll: Planck.getProperty("/Client/Librarian/SearchAll")

    readonly property QObjProperty pFocusArea: Planck.getProperty("/Qml/ControlFocus/FocusArea")
    readonly property string currentFocusArea: pFocusArea && pFocusArea.translator ? pFocusArea.translator.string : ""

    readonly property bool isCurrentFocusArea: currentFocusArea === FocusAreaSearchField

    readonly property QObjProperty pSelectDatabaseSource: Planck.getProperty("/GUI/SelectDatabaseSource")
    readonly property bool selectDatabaseSource: pSelectDatabaseSource && pSelectDatabaseSource.translator
        ? pSelectDatabaseSource.translator.state
        : false

    readonly property QObjProperty pCollectionCategories: Planck.getProperty("/Client/Librarian/CollectionCategories")
    readonly property string collectionCategories: pCollectionCategories && pCollectionCategories.translator
        ? pCollectionCategories.translator.string
        : ""
    property string activeCollectionCategoriesSearch: ""
    property var searchConstraints

    readonly property var titleRoleMap: ({
        song: "Title",
        artist: "Artist",
        album: "Album",
        length: "Length",
        key: "Key",
        comment: "Comment",
        bpm: "BPM",
        genre: "Genre",
        label: (Math.scI18n ? Math.scI18n.t("Подпись") : "Подпись"),
        year: "Year",
        dateImported: "Date Added",
        filename: "Filename",
    })

    readonly property var menuRoles: {
        ;[
            "song",
            "artist",
            "album",
            "length",
            "key",
            "comment",
            "bpm",
            "genre",
            "label",
            "year",
            "dateImported",
            "filename",
        ]
    }

    property bool showDialog: false
    property Item dialog

    property real menuRowHeight: 70
    property real menuRowWidth: 400
    property real menuSpacing: 5
    property real menuY: 92

    ActionTranslatorStateChangeNotifier {
        prop: Planck.getProperty("/Client/Librarian/Search")
        onChanged: {
            if (visible) {
                forceFocus()
            }
        }
    }

    Item {
        id: focusKeeper

        function releaseFocus() {
            const focusKeeping = activeFocus
            const searchLostFocusWhilePending = !search.activeFocus && search.isCurrentFocusArea
            if (!search.resultsPending && (focusKeeping || searchLostFocusWhilePending) && search.hasResults) {
                search.pFocusArea.translator.string = FocusAreaTracklist
            }
        }

        Connections {
            target: Planck.librarianController.collectionController
            function onTrackCollectionComplete() {
                focusKeeper.releaseFocus()
            }
        }
    }

    onResultsPendingChanged: {
        if (!resultsPending) {
            focusKeeper.releaseFocus()
        }
    }

    ActionTranslatorStateChangeNotifier {
        prop: Planck.getProperty("/Client/Librarian/SearchController/FocusAreaControlAction")
        enabled: visible && search.activeFocus
        onChanged: {
            moveFocus()
        }
    }

    function moveFocus() {
        if (searchField.text.length > 0) {
            if (hasResults && !resultsPending) {
                pFocusArea.translator.string = FocusAreaTracklist
            } else {
                focusKeeper.forceActiveFocus()
            }
        } else {
            pFocusArea.translator.string = FocusAreaCollections
        }
    }

    signal accepted()
    onAccepted: moveFocus()

    signal done()
    signal gotReset()

    function forceFocus() {
        if (visible) {
            searchField.forceActiveFocus()
        }
    }

    function reset() {
        if (collectionCategories === CollectionCategoryPlanck ||
            collectionCategories === CollectionCategoryOfflineLibrary) {
            searchField.reset()
            activeCollectionCategoriesSearch = ""
        }
    }

    function retrigger() {
        pSearchString.translator.string = searchField.text
    }

    onIsCurrentFocusAreaChanged: {
        if (visible && isCurrentFocusArea && !activeFocus) {
            forceFocus()
        }
    }

    onActiveFocusChanged: {
        if (visible && activeFocus && !isCurrentFocusArea) {
            pFocusArea.translator.string = FocusAreaSearchField
        }
    }

    onVisibleChanged: {
        if (visible && activeCollectionCategoriesSearch !== "") {
            searchField.text = activeCollectionCategoriesSearch
            activeCollectionCategoriesSearch = ""
        }
    }

    onSearchStringChanged: {
        if (searchField.text !== searchString) {
            searchField.text = searchString
        }
    }

    ActionTranslatorStateChangeNotifier {
        prop: Planck.getProperty("/Client/Preferences/ResetAll")
        enabled: prop && prop.translator.state
        onChanged: {
            Planck.librarianController.resetSearchConstraintsToDefaults()
        }
    }

    onSearchConstraintsChanged: {
        const constraints = Object.keys(searchConstraints)

        if (constraints.length === 0) {
            pSearchAll.translator.state = true
        } else {
            Planck.librarianController.setSearchConstraint(constraints)
        }
    }

    PrimaryButton {
        id: refineIconMouseArea
        objectName: "SearchCriteriaMenu_Button"

        iconItem: Icons.SearchWithDropdown {}
        iconSize: 48
        implicitHeight: statusBar.height
        implicitWidth: statusBar.height

        backgroundColor: "transparent"
        foregroundColor: pressed ? Style.active01Color : Style.icon02Color

        onClicked: {
            if (!dialog) {
                dialog = root.openDialog(Qt.resolvedUrl("./SearchMenuDialog.qml"))
                showMenu()
            }
        }

        function showMenu() {
            dialog.objectName = "SearchCriteriaMenu"
            dialog.rowHeight = menuRowHeight
            dialog.rowWidth = menuRowWidth
            dialog.menuSpacing = menuSpacing
            dialog.bodyYOffset = menuY
            dialog.titleRoleMap = titleRoleMap
            dialog.searchConstraint = searchConstraints
            dialog.roles = menuRoles
            dialog.visible = true
            dialog.onScreen = true

            dialog.forceActiveFocus()

            dialog.searchConstraintChanged.connect(function () {
                searchConstraints = dialog.searchConstraint
            })
        }
    }

    MouseArea {
        anchors {
            left: searchField.left
            right: searchField.right
            top: parent.top
            bottom: searchField.bottom
        }
        onClicked: searchField.forceActiveFocus()
    }

    EmbeddedTextInput {
        id: searchField
        objectName: "SearchField"
        anchors {
            top: parent.top
            bottom: parent.bottom
            left: hasSearchRefineMenu ? refineIconMouseArea.right : parent.left
            right: parent.right
        }

        placeholderText: "Search"
        placeholderColor: Style.font01Color
        backgroundColor: "transparent"
        textColor: Style.font02Color
        fieldFont: Style.fontTitle
        leftTextPadding: 10

        onReset: {
            if (!selectDatabaseSource) {
                search.done()
            }

            search.gotReset()
        }

        onAccepted: {
            search.done()
            search.accepted()
        }

        onTextChanged: {
            pSearchString.translator.string = text
        }
    }

    Component.onCompleted: {
        var currentSearchConstraints = Planck.librarianController.searchConstraintRolesList()
        var currentSearchConstraintsObj = {}
        for (var roleIndex = 0; roleIndex < currentSearchConstraints.length; ++roleIndex) {
            currentSearchConstraintsObj[currentSearchConstraints[roleIndex]] = true
        }
        searchConstraints = currentSearchConstraintsObj
    }
}
