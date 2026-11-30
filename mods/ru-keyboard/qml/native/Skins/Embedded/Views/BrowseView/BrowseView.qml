import QtQuick 2.15
import QtQml 2.7
import QtQuick.Layouts 1.15
import airQuick 1.0
import StateMap 1.0
import Planck 1.0
import EngineOS.UI.Style 1.0
import "../../Items"
import "../../Items/MessageBoxes"
import "../Common"
import "../RemoteHostScreen"
import "../StatusBar"
import "../StatusBar/Controls"
import "../Streaming"
import "Components"

FocusScope {
    id: browseView
    objectName: "Browser"

    readonly property QObjProperty pEjectDatabaseSource: Planck.getProperty("/GUI/EjectDatabaseSource")
    readonly property bool ejectDatabaseSource: pEjectDatabaseSource && pEjectDatabaseSource.translator
        ? pEjectDatabaseSource.translator.state
        : false

    readonly property QObjProperty pFocusArea: Planck.getProperty("/Qml/ControlFocus/FocusArea")
    readonly property string focusArea: pFocusArea && pFocusArea.translator ? pFocusArea.translator.string : ""

    readonly property QObjProperty pTouchFxViewEnabled: Planck.getProperty("/GUI/TouchFxViewEnabled")
    readonly property bool touchFxViewEnabled: pTouchFxViewEnabled.translator && pTouchFxViewEnabled.translator.state

    readonly property QObjProperty pCurrentDevice: Planck.getProperty(
        "/Client/Librarian/DevicesController/CurrentDevice"
    )
    readonly property string currentDevice: pCurrentDevice && pCurrentDevice.translator
        ? pCurrentDevice.translator.string
        : ""

    readonly property QObjProperty pSidebarCollections: Planck.getProperty("/Client/Librarian/SidebarCollections")
    readonly property var collections: pSidebarCollections && pSidebarCollections.translator
        ? pSidebarCollections.translator.entries
        : []

    readonly property QObjProperty pCollections: Planck.getProperty("/Client/Librarian/Collections")
    readonly property string currentCollection: pCollections && pCollections.translator
        ? pCollections.translator.string
        : ""

    readonly property QObjProperty pCollectionCategory: Planck.getProperty("/Client/Librarian/CollectionCategories")
    readonly property string currentCollectionCategory: pCollectionCategory && pCollectionCategory.translator
        ? pCollectionCategory.translator.string
        : ""

    readonly property QObjProperty pSongEditMode: Planck.getProperty("/Client/Librarian/SongEditMode")
    readonly property bool songEditMode: pSongEditMode && pSongEditMode.translator
        ? pSongEditMode.translator.state
        : false

    readonly property QObjProperty pSongEditCollection: Planck.getProperty("/Client/Librarian/SongEditCollection")
    readonly property string songEditCollection: pSongEditCollection && pSongEditCollection.translator
        ? pSongEditCollection.translator.string
        : ""

    readonly property string viewCollection: songEditMode ? songEditCollection : currentCollection

    readonly property QObjProperty pBack: Planck.getRedirectProperty("/Qml/ControlFocus/Back")

    readonly property QObjProperty pSongListLayoutStyle: Planck.getProperty("/GUI/SongListLayoutStyle")
    readonly property string songListLayoutStyle: pSongListLayoutStyle && pSongListLayoutStyle.translator
        ? pSongListLayoutStyle.translator.string
        : "Large"

    property alias trackListObject: trackList
    property bool showFiltersPanel: false

    readonly property bool trackListEmpty: trackList.rowCount === 0
    readonly property bool trackListUpdating: trackList.updating
    readonly property bool trackListUpdatingHintVisible: trackList.updatingHintVisible
    readonly property bool streamingFiltersVisible: streamingFilter.visible
    readonly property var trackListCollectionController: trackList.collectionController
    readonly property bool isPortraitView: PlanckGUI.views.isPortrait
    readonly property bool isLandscapeView: !isPortraitView
    property bool streamingAccountSelected: Planck.librarianController.streamingInterfaceController.accountSelected
    property bool streamingSearch: currentCollection === CollectionNameStreamingSearch && streamingAccountSelected
    property StreamingProviderInterface provider: Planck.librarianController.streamingInterfaceController
        .selectedProvider
    property string providerType: provider ? provider.providerType : ""
    property bool playlistBankRecallInProgress: Planck.librarianController.playlistBankController
        .playlistBankRecallInProgress

    property bool showPlaylistTree: !PlanckGUI.views.browseViewController.showExtendedTrackList
    property bool isCurrentRemoteHostScreenCollection: browseView.currentCollection ===
        CollectionNameRemoteHostScreenPlaylists
    onIsCurrentRemoteHostScreenCollectionChanged: {
        toggleExtendedTrackListView()
    }
    Connections {
        target: PlanckGUI.views.browseViewController
        function onShowExtendedTrackListChanged() {
            browseView.toggleExtendedTrackListView()
        }
    }
    function toggleExtendedTrackListView() {
        if (browseView.isPortraitView &&
            ((filters && filters.enabled) || (streamingFilter && streamingFilter.enabled)) &&
            !isCurrentRemoteHostScreenCollection) {
            return
        }

        const bottomDetectionThreshold = 50
        const tracksFromEndToShowOffset = 10

        let wasScrolledToBottom = false
        if (browseView.isPortraitView && trackList.contentHeight > 0) {
            const distanceFromBottom = trackList.contentHeight - (trackList.contentY + trackList.height)
            wasScrolledToBottom = distanceFromBottom <= bottomDetectionThreshold
        }

        browseView.showPlaylistTree = !PlanckGUI.views.browseViewController.showExtendedTrackList

        if (browseView.isPortraitView && !browseView.showPlaylistTree) {
            Qt.callLater(function () {
                if (wasScrolledToBottom) {
                    const targetIndex = Math.max(0, trackList.rowCount - tracksFromEndToShowOffset)
                    trackList.positionViewAtIndex(targetIndex)
                } else {
                    trackList.positionViewAtCurrentIndex()
                }
            })
        }
    }

    Connections {
        target: Planck.getProperty("/Qml/CloseCurrentDialogAndShowBrowseView").translator
        enabled: browseView.touchFxViewEnabled
        function onStateChanged() {
            const pCloseDialogs = Planck.getProperty("/GUI/CloseDialogs")
            if (pCloseDialogs.translator && !pCloseDialogs.translator.state) {
                pCloseDialogs.translator.state = true
            }
            const pShowBrowseView = Planck.getProperty("/GUI/ShowBrowseView")
            if (pShowBrowseView.translator && !pShowBrowseView.translator.state) {
                pShowBrowseView.translator.state = true
            }
        }
    }

    signal updateStreamingPlaylistWhenEnabled()
    signal updateStreamingSearchWhenEnabled()
    signal resetFilter()
    signal selectFilter()
    signal retriggerSearch()
    signal resetSearch()

    onFocusAreaChanged: {
        if (!isPortraitView || browseView.currentCollection !== CollectionNameSearch || browseView.SongEditMode) {
            return
        }

        if (focusArea === FocusAreaCollections) {
            showFiltersPanel = true
        }
    }

    onShowFiltersPanelChanged: {
        if (browseView.isPortraitView && !showFiltersPanel) {
            pFocusArea.translator.string = FocusAreaTracklist
        }
    }

    onCurrentCollectionChanged: {
        switch (currentCollection) {
            case CollectionNameCraylist:
                craylist.updateContentWhenEnabled = !craylist.enabled
                break

            case CollectionNameHistory:
                history.updateContentWhenEnabled = !history.enabled
                break

            case CollectionNameFiles:
                files.updateContentWhenEnabled = !files.enabled
                break

            case CollectionNameSearch:
                Planck.librarianController.craylistController.rememberSearchListIndex()
                Planck.librarianController.craylistController.setSearchMode(
                    Planck.librarianController.craylistController.lastSearchMode,
                    true
                )
                browseView.resetFilter()
                break

            case CollectionNameStreamingFiles:
                statusBar.filtersApplied = false
                streamingFiles.updateContentWhenEnabled = !streamingFiles.enabled
                break

            case CollectionNameStreamingPlaylists:
                statusBar.filtersApplied = false
                updateStreamingPlaylistWhenEnabled()
                break

            case CollectionNameStreamingSearch:
                Planck.librarianController.streamingPlaylistsController.setSearchMode(
                    Planck.librarianController.streamingPlaylistsController.lastSearchMode,
                    true
                )
                statusBar.filtersApplied = false
                updateStreamingSearchWhenEnabled()
                break
        }
    }

    onCurrentDeviceChanged: {
        if (currentCollectionCategory === CollectionCategoryPlanck ||
            currentCollectionCategory === CollectionCategoryOfflineLibrary) {
            if (currentDevice.length > 0) {
                if (currentCollectionCategory === CollectionCategoryPlanck &&
                    Planck.librarianController.isCurrentlySelectedDatabaseEmpty() &&
                    !Planck.librarianController.isStreamingDevice(currentDevice)) {
                    pCollections.translator.string = CollectionNameFiles
                } else {
                    pCollections.translator.string = CollectionNameCraylist
                }
            }
            resetSearch()
        }
    }

    GridLayout {
        anchors.fill: parent
        flow: browseView.isPortraitView ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rowSpacing: 2
        columnSpacing: 2
        Item {
            z: 2
            id: playlistTree
            objectName: "Browser_Playlist_Tree"

            property alias playlistTreeAnimationRunning: playlistTreeAnimation.running
            readonly property int portraitPlaylistMaxHeight: parent.height * 0.5
            readonly property int landscapePlaylistMaxWidth: 403
            readonly property int playlistMaxSize: browseView.isPortraitView
                ? portraitPlaylistMaxHeight
                : landscapePlaylistMaxWidth
            property int playlistCurrentSize: browseView.showPlaylistTree ? playlistMaxSize : 0

            Behavior on playlistCurrentSize {
                enabled: !browseView.playlistBankRecallInProgress
                PropertyAnimation {
                    id: playlistTreeAnimation
                    duration: Style.animationDuration
                    easing.type: browseView.isPortraitView && playlistTree.visible ? Easing.InCubic : Easing.OutCubic
                }
            }

            Layout.fillHeight: browseView.isLandscapeView
            Layout.fillWidth: browseView.isPortraitView
            Layout.preferredWidth: browseView.isPortraitView ? 0 : playlistCurrentSize
            Layout.preferredHeight: browseView.isPortraitView
                ? !browseView.showFiltersPanel && trackList.hasSearch
                    ? 80
                    : playlistCurrentSize
                : 0
            focus: playlistCurrentSize !== 0 &&
                !playlistTreeAnimationRunning &&
                !browseView.playlistBankRecallInProgress
            visible: playlistCurrentSize !== 0

            function onContainerVisibleChanged(container) {
                if (container.visible) {
                    container.updateContent()
                }
            }

            Craylist {
                id: craylist
                objectName: "Browser_Craylists"
                anchors.fill: parent
                songEditMode: browseView.songEditMode
                enabled: browseView.currentCollection === CollectionNameCraylist
                visible: enabled && playlistTree.visible
                trackListCount: trackList.rowCount
                onContentUpdateOnEnabled: Qt.callLater(trackList.requestViewUpdate)
                rememberLocationViewId: "CraylistBreadcrumbViewRememberLocation"
            }

            Rectangle {
                // Empty rectangle needed so the animation doesn't show the background color
                id: preparelist
                objectName: "Browser_Prepare"
                anchors.fill: parent
                enabled: browseView.currentCollection === CollectionNamePreparelist
                visible: enabled && playlistTree.visible
                color: Style.surface01Color
            }

            Historylist {
                id: history
                objectName: "Browser_History"
                anchors.fill: parent
                songEditMode: browseView.songEditMode
                enabled: browseView.currentCollection === CollectionNameHistory
                visible: enabled && playlistTree.visible
                trackListCount: trackList.rowCount
                onContentUpdateOnEnabled: Qt.callLater(trackList.requestViewUpdate)
                rememberLocationViewId: "HistoryBreadcrumbViewRememberLocation"
            }

            Files {
                id: files
                objectName: "Browser_Files"
                anchors.fill: parent
                songEditMode: browseView.songEditMode
                enabled: browseView.currentCollection === CollectionNameFiles
                visible: enabled && playlistTree.visible
                trackListCount: trackList.rowCount
                onContentUpdateOnEnabled: Qt.callLater(trackList.requestViewUpdate)
            }

            Streaming {
                id: streaming
                anchors.fill: parent
                songEditMode: browseView.songEditMode
                enabled: browseView.currentCollection === CollectionNameStreaming
                visible: enabled && playlistTree.visible
                trackListCount: trackList.rowCount
                onContentUpdateOnEnabled: Qt.callLater(trackList.requestViewUpdate)
            }

            Loader {
                id: streamingPlaylists
                anchors.fill: parent
                active: streaming.accountSelected
                sourceComponent: StreamingPlaylists {
                    objectName: "Browser_Streaming_Playlists"
                    anchors.fill: parent
                    songEditMode: browseView.songEditMode
                    enabled: browseView.currentCollection === CollectionNameStreamingPlaylists
                    visible: enabled && playlistTree.visible
                    trackListCount: trackList.rowCount
                    onContentUpdateOnEnabled: Qt.callLater(trackList.requestViewUpdate)
                    isActive: enabled

                    Connections {
                        target: browseView
                        function onUpdateStreamingPlaylistWhenEnabled() {
                            updateContentWhenEnabled = true
                        }
                    }
                }
            }

            StreamingFiles {
                id: streamingFiles
                objectName: "Streaming_Browser_Files"
                anchors.fill: parent
                songEditMode: browseView.songEditMode
                enabled: browseView.currentCollection === CollectionNameStreamingFiles
                visible: enabled && playlistTree.visible
                trackListCount: trackList.rowCount
                onContentUpdateOnEnabled: Qt.callLater(trackList.requestViewUpdate)
                isActive: enabled
            }

            Loader {
                id: remoteHostScreenPlaylists
                anchors.fill: parent
                active: true
                sourceComponent: RemoteHostScreenPlaylists {
                    objectName: "Browser_Remote_Screen_Host_Playlists"
                    anchors.fill: parent
                    enabled: browseView.currentCollection === CollectionNameRemoteHostScreenPlaylists
                    visible: browseView.currentCollection === CollectionNameRemoteHostScreenPlaylists &&
                        playlistTree.visible
                    trackListCount: trackList.rowCount
                }
            }

            ColumnLayout {
                id: searchLayout
                objectName: "SearchLayout"
                anchors.fill: parent
                visible: trackList.hasSearch
                spacing: browseView.isPortraitView ? 0 : 4

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 80
                    visible: browseView.isPortraitView

                    LegacyStatusBar {
                        id: statusBar
                        anchors.fill: parent
                        expandedStatusBarEnabled: true
                        filtersApplied: false
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Filters {
                        id: filters
                        objectName: "Browser_TrackList_Filters"
                        enabled: trackList.hasFilter
                        visible: enabled
                        anchors.fill: parent

                        pControllerCurrentIndex: Planck.getProperty(
                            "/Client/Librarian/FilterBoxController/CurrentIndex"
                        )
                        pControllerAction: Planck.getProperty(
                            "/Client/Librarian/FilterBoxController/OpenOrCloseCurrentIndex"
                        )
                        verticalMissingContentHintOffset: -94
                        trackListCount: trackList.rowCount
                        onIsRootLevelChanged: {
                            if (enabled && isRootLevel) {
                                filters.filtersApplied = false
                                Planck.librarianController.craylistController.select(
                                    Planck.librarianController.craylistController.lastSelectedIndex
                                )
                                browseView.retriggerSearch()
                            }
                        }
                        onFiltersAppliedChanged: {
                            statusBar.filtersApplied = filters.filtersApplied
                        }
                        onEnabledChanged: {
                            if (browseView.isLandscapeView) {
                                return
                            }
                            browseView.showPlaylistTree = true
                        }
                        Connections {
                            target: browseView
                            function onResetFilter() {
                                statusBar.filtersApplied = false
                                filters.reset()
                            }
                        }
                        Connections {
                            target: browseView
                            function onSelectFilter() {
                                filters.select()
                            }
                        }
                    }

                    StreamingFilter {
                        id: streamingFilter
                        enabled: browseView.streamingSearch && !filters.enabled
                        visible: enabled
                        trackListCount: trackList.rowCount
                        isActive: enabled
                        anchors.fill: parent

                        Connections {
                            target: browseView
                            function onUpdateStreamingSearchWhenEnabled() {
                                streamingFilter.updateContentWhenEnabled = true
                            }
                        }
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 8
                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: Style.surfaceCast01Color
                            }
                            GradientStop {
                                position: 1
                                color: "transparent"
                            }
                        }
                    }
                }
            }
        }

        Component {
            id: singleLibraryViewHeaderComponent

            SingleLibraryViewHeader {
                readonly property bool isRemoteHostScreenView: browseView.currentCollection ===
                        CollectionNameRemoteHostScreenPlaylists && PlanckGUI.views.remoteHostScreenLibraryView

                Layout.fillWidth: true
                Layout.preferredHeight: listNameCurrentHeight
                z: 2
                visible: browseView.isPortraitView &&
                    (!browseView.showPlaylistTree || playlistTree.playlistTreeAnimationRunning) &&
                    browseView.currentCollection === CollectionNameRemoteHostScreenPlaylists &&
                    PlanckGUI.views.browseViewController.showSingleLibraryView
                opacity: playlistTree.visible ? 0 : 1

                pCurrentIndex: Planck.getProperty(
                    "/Client/Librarian/RemoteHostScreenSingleLibraryViewHeader/CurrentIndex"
                )
                pFocusArea: Planck.getProperty("/Qml/ControlFocus/FocusArea")
                touchEnabled: PlanckGUI.views.browseViewController.showSingleLibraryView &&
                    !PlanckGUI.views.remoteHostScreenLibraryView.collectionHeaderSelectable

                listNameHeight: 80
                listNameCurrentHeight: browseView.showPlaylistTree ? 0 : listNameHeight
                backEnabled: browseView.currentCollection !== CollectionNamePreparelist
                backButtonVisible: isRemoteHostScreenView
                    ? PlanckGUI.views.remoteHostScreenLibraryView.headerHasParent
                    : false
                forwardEnabled: isRemoteHostScreenView
                    ? PlanckGUI.views.remoteHostScreenLibraryView.headerHasChildren
                    : false
                forwardButtonVisible: isRemoteHostScreenView
                    ? PlanckGUI.views.remoteHostScreenLibraryView.headerHasChildren
                    : false
                playlistBankRecallInProgress: browseView.playlistBankRecallInProgress
                listNameAnimationEasingType: playlistTree.visible ? Easing.InCubic : Easing.OutCubic
                iconSource: isRemoteHostScreenView
                    ? PlanckGUI.views.remoteHostScreenLibraryView.playlistCurrentIcon
                    : ""
                iconAdjustsForDayMode: isRemoteHostScreenView
                    ? PlanckGUI.views.remoteHostScreenLibraryView.playlistCurrentIconAdjustsForDayMode
                    : false

                onForwardClicked: {
                    PlanckGUI.views.remoteHostScreenLibraryView &&
                        PlanckGUI.views.remoteHostScreenLibraryView.forwardButtonPressed()
                }

                onBackClicked: {
                    PlanckGUI.views.remoteHostScreenLibraryView &&
                        PlanckGUI.views.remoteHostScreenLibraryView.backButtonPressed()
                }
            }
        }

        Component {
            id: listNameContainerComponent

            Item {
                id: listNameContainer
                readonly property int listNameHeight: 80
                property int listNameCurrentHeight: browseView.showPlaylistTree ? 0 : listNameHeight
                Layout.fillWidth: true
                Layout.preferredHeight: listNameCurrentHeight
                z: 2
                visible: browseView.isPortraitView &&
                    (!browseView.showPlaylistTree || playlistTree.playlistTreeAnimationRunning) &&
                    (browseView.currentCollection === CollectionNameCraylist ||
                        browseView.currentCollection === CollectionNameFiles ||
                        browseView.currentCollection === CollectionNameHistory ||
                        browseView.currentCollection === CollectionNameStreamingFiles ||
                        browseView.currentCollection === CollectionNameStreamingPlaylists ||
                        browseView.currentCollection === CollectionNamePreparelist ||
                        (browseView.currentCollection === CollectionNameRemoteHostScreenPlaylists &&
                            !PlanckGUI.views.browseViewController.showSingleLibraryView))

                opacity: playlistTree.visible ? 0 : 1

                Rectangle {
                    anchors.fill: parent
                    color: mouseArea.pressed ? Style.focus02Color : Style.focus01Color
                }

                ListName {
                    id: listName
                    visible: listNameContainer.listNameCurrentHeight === listNameContainer.listNameHeight
                    anchors.fill: parent
                    showFolderNameInFolderView: true
                    customFont: headerFont.font
                    iconSource: browseView.currentCollection === CollectionNameRemoteHostScreenPlaylists &&
                    PlanckGUI.views.remoteHostScreenLibraryView
                        ? PlanckGUI.views.remoteHostScreenLibraryView.playlistCurrentIcon
                        : ""
                    iconAdjustsForDayMode: browseView.currentCollection === CollectionNameRemoteHostScreenPlaylists &&
                    PlanckGUI.views.remoteHostScreenLibraryView
                        ? PlanckGUI.views.remoteHostScreenLibraryView.playlistCurrentIconAdjustsForDayMode
                        : false
                    AIRFont {
                        id: headerFont
                        pointSizeF: 26
                        family: root.robotoRegularFontLoader.name
                    }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    enabled: browseView.currentCollection !== CollectionNamePreparelist
                    onClicked: {
                        PlanckGUI.views.browseViewController.showExtendedTrackList =
                            !PlanckGUI.views.browseViewController.showExtendedTrackList
                        if (pBack.translator) {
                            pBack.translator.state = true
                        }
                        if (browseView.currentCollection === CollectionNameRemoteHostScreenPlaylists &&
                            browseView.pFocusArea &&
                            browseView.pFocusArea.translator) {
                            browseView.pFocusArea.translator.string = FocusAreaCollections
                        }
                    }
                }

                Behavior on listNameCurrentHeight {
                    enabled: !browseView.playlistBankRecallInProgress
                    PropertyAnimation {
                        id: listNameAnimation
                        duration: Style.animationDuration
                        easing.type: playlistTree.visible ? Easing.InCubic : Easing.OutCubic
                    }
                }
            }
        }

        Loader {
            id: headerLoader

            Layout.fillWidth: true
            Layout.preferredHeight: item ? item.listNameCurrentHeight : 0
            z: 2

            visible: browseView.isPortraitView &&
                (!browseView.showPlaylistTree || playlistTree.playlistTreeAnimationRunning)

            readonly property bool loadSingleLibraryViewHeader: browseView.currentCollection ===
                    CollectionNameRemoteHostScreenPlaylists &&
                PlanckGUI.views.browseViewController.showSingleLibraryView

            sourceComponent: loadSingleLibraryViewHeader ? singleLibraryViewHeaderComponent : listNameContainerComponent
        }

        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true
            z: 1
            TrackList {
                id: trackList
                objectName: "Browser_TrackList"
                anchors.fill: parent

                visible: browseView.currentCollectionCategory === CollectionCategoryRemoteHostScreen ||
                    browseView.currentCollectionCategory === CollectionCategoryOfflineLibrary ||
                    browseView.currentCollectionCategory === CollectionCategoryPlanck ||
                    streamingAccountSelected
                hasSearchRefineMenu: Planck.getProperty("/Client/Librarian/CollectionCategories").translator.string ===
                        CollectionCategoryPlanck ||
                    Planck.getProperty("/Client/Librarian/CollectionCategories").translator.string ===
                        CollectionCategoryOfflineLibrary ||
                    Planck.librarianController.streamingInterfaceController.hasSearchRefineMenu
                hasSearch: browseView.currentCollection === CollectionNameSearch && !browseView.SongEditMode
                hasFilter: browseView.currentCollection === CollectionNameSearch && !browseView.SongEditMode

                showFileNamesOnly: (viewCollection === CollectionNameFiles || alwaysShowFileNamesOnly) &&
                    currentCollectionCategory === CollectionCategoryPlanck
                dragHandleObjectName: "Browser_TrackList_DragHandle"

                currentCollection: browseView.currentCollection
                currentCollectionCategory: browseView.currentCollectionCategory

                property bool alwaysShowFileNamesOnly: Planck.getProperty(
                    "/Client/Preferences/Profile/Application/DisplayFileName"
                ).translator.state

                onAlwaysShowFileNamesOnlyChanged: {
                    Planck.librarianController.collectionController.sortColumn("bpm", Qt.AscendingOrder, false)
                }

                isPrepareList: viewCollection === CollectionNamePreparelist
                isFileSystemList: viewCollection === CollectionNameFiles ||
                    viewCollection === CollectionNameStreamingFiles
                isHybridModeSource: viewCollection === CollectionNameRemoteHostScreenPlaylists
                collectionController: Planck.librarianController.currentCollectionController
                model: collectionController.collectionModel
                pCurrentIndex: Planck.getProperty("/Client/Librarian/%1/CurrentIndex".arg(collectionController.who()))
                showTrackNumber: collectionController && collectionController.showTrackNumber
                activeDuringTrackInfoOverlay: true

                readonly property QObjProperty pSearching: Planck.getProperty("/Client/Librarian/Collection/Searching")
                readonly property bool isSearching: pSearching && pSearching.translator
                    ? pSearching.translator.state
                    : false

                missingContentHint: {
                    if (isSearching || collectionController.isCollectionJobRunning) {
                        ;("")
                    } else if (collectionController && collectionController.isCurrentCollectionFileSystem) {
                        ;("No tracks on this folder level.\nTracks may be contained in subfolders.")
                    } else if (collectionController && collectionController.isCurrentCollectionHistorylist) {
                        ;("Select a year or month folder, or a history list to view history content.")
                    } else {
                        ;("Треки не найдены")
                    }
                }
            }
        }
    }

    onStateChanged: {
        Qt.callLater(trackList.requestViewUpdate)
        Qt.callLater(trackList.positionViewAtCurrentIndex)
    }

    states: [
        State {
            name: "RemoteHostScreen"
            when: browseView.currentCollection === CollectionNameRemoteHostScreenPlaylists
        },
        State {
            name: "Preparelist"
            when: browseView.currentCollection === CollectionNamePreparelist
            PropertyChanges {
                target: trackList
                collectionController: Planck.librarianController.preparelistController
                pCurrentIndex: Planck.getProperty("/Client/Librarian/Preparelist/CurrentIndex")
                model: Planck.librarianController.devicesController.selectedDevicePreparelistModel
                showTrackNumber: false
                focusArea: FocusAreaPrepare
                focus: true
                missingContentHint: {
                    if (!currentDevice) {
                        ;("Unable to add tracks to the Prepare list with no source drive selected.\nInsert and select a valid source first.")
                    } else if (Planck.librarianController.devicesController.isCurrentDeviceReadOnly) {
                        ;("Unable to add tracks to the Prepare list with a read-only source drive.")
                    } else {
                        ;`No tracks have been added.<br>Add a track to the Prepare list ${
                            Config.device.useShiftBackAsPrepare
                                ? "by shift<br>pressing the Back button"
                                : Config.device.hasBrowseEncoder
                                  ? "by shift pressing the Browse knob"
                                  : "by swiping a track to the left"
                        }.`
                    }
                }
                verticalMissingContentHintOffset: -2
            }
        },
        State {
            name: "StreamingInfo"
            when: !browseView.streamingAccountSelected &&
                browseView.currentCollectionCategory === CollectionCategoryStreaming
            PropertyChanges {
                target: playlistTree
                focus: false
            }
            PropertyChanges {
                target: trackList
                visible: false
            }
        },
        State {
            name: "StreamingTrackPlaylists"
            when: browseView.streamingAccountSelected &&
                browseView.currentCollection === CollectionNameStreamingPlaylists
            PropertyChanges {
                target: trackList
                collectionController: Planck.librarianController.streamingCollectionController
                pCurrentIndex: Planck.getProperty("/Client/Librarian/StreamingCollection/CurrentIndex")
                model: collectionController ? collectionController.collectionModel : undefined
                focus: true
                missingContentHint: (Math.scI18n ? Math.scI18n.t("Треки не найдены") : "Треки не найдены")
            }
        },
        State {
            name: "StreamingTrackFiles"
            when: browseView.streamingAccountSelected && browseView.currentCollection === CollectionNameStreamingFiles
            PropertyChanges {
                target: trackList
                collectionController: Planck.librarianController.streamingCollectionController
                pCurrentIndex: Planck.getProperty("/Client/Librarian/StreamingCollection/CurrentIndex")
                model: collectionController ? collectionController.collectionModel : undefined
                focus: true
                missingContentHint: (Math.scI18n ? Math.scI18n.t("Файлы не найдены") : "Файлы не найдены")
            }
        },
        State {
            name: "StreamingTrackSearch"
            when: browseView.streamingAccountSelected && browseView.currentCollection === CollectionNameStreamingSearch
            PropertyChanges {
                target: playlistTree
                focus: false
            }
            PropertyChanges {
                target: trackList
                collectionController: Planck.librarianController.streamingCollectionController
                pCurrentIndex: Planck.getProperty("/Client/Librarian/StreamingCollection/CurrentIndex")
                model: collectionController ? collectionController.collectionModel : undefined
                showTrackNumber: false
                focus: true
                missingContentHint: (Math.scI18n ? Math.scI18n.t("Треки не найдены") : "Треки не найдены")
                hasSearch: true
            }
        }
    ]
}
