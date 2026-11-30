import QtQuick 2.0
import Planck 1.0
import QtQuick.Controls 2.12
import QtQml.Models 2.3
import QtQml 2.15
import airQuick 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0
import "../../../../Items"
import "../../../../Items/MessageBoxes"

StackView {
    id: stackView
    anchors.fill: parent

    property real spinnerRotation: 0
    property int fetchCount: 0

    property bool isPopping: false
    property bool showScrollBar: true

    readonly property string currentItemId: currentItem ? currentItem.currentId : ""
    readonly property string currentItemTitle: currentItem ? currentItem.currentTitle : ""
    readonly property string currentItemPath: currentItem ? currentItem.path : ""
    readonly property int currentIndex: currentItem ? currentItem.currentRowIndex : -1
    readonly property Component stackViewDelegate: stackViewDelegate
    property alias displayFont: rowDisplayFont.font
    readonly property bool isCurrentItemScrolling: currentItem && currentItem.isScrolling
    readonly property var parentItem: depth > 1 ? get(depth - 2) : null

    readonly property QObjProperty pIsSelectingDevice: Planck.getProperty(
        "/Client/Librarian/DevicesController/IsSelectingDevice"
    )
    readonly property bool isSelectingDevice: pIsSelectingDevice && pIsSelectingDevice.translator
        ? pIsSelectingDevice.translator.state
        : false

    property var queuedSelectionInfo: ({ index: null, push: false, shouldAnimate: true })

    function selectIndexInDelegate(modelIndex, push, shouldAnimate = true) {
        if (busy) {
            queuedSelectionInfo.index = modelIndex
            queuedSelectionInfo.push = push
            queuedSelectionInfo.shouldAnimate = shouldAnimate
        } else if (currentItem) {
            currentItem.select(modelIndex, true)
            if (push) {
                Qt.callLater(() => {
                    breadcrumbView.push(shouldAnimate)
                })
            }
        }
    }

    function deepSelectRememberedLocation(
        modelIndex,
        shouldPush = false,
        shouldAnimate = true,
        selectRootLevel = false
    ) {
        if (!currentItem) {
            return
        }
        let indexesToSelect = []
        let ancestor = modelIndex
        let isChild = false
        while (ancestor && ancestor.valid) {
            indexesToSelect.push(ancestor)
            if (currentItem.model.hasDirectChild(ancestor)) {
                isChild = true
                break
            }
            ancestor = ancestor.parent
        }

        if (!isChild) {
            if (selectRootLevel) {
                selectIndexInDelegate(modelIndex.parent, shouldPush, shouldAnimate)
            }
            return
        }

        for (let index = indexesToSelect.pop(); index; index = indexesToSelect.pop()) {
            if (indexesToSelect.length > 0) {
                stackView.currentItem.currentRowIndex = index.row
                let childModel = createChildModelComponent(currentItem, currentItem.model, index.row)
                const itemId = currentItem.model.data(index)
                push(
                    stackViewDelegate,
                    {
                        model: childModel,
                        name: itemId,
                        path: stackView.currentItemPath + "\x01" + itemId,
                        currentRowIndex: defaultSubIndex,
                        defaultRowIndex: defaultSubIndex,
                    },
                    StackView.Immediate
                )
            } else {
                selectIndexInDelegate(index, shouldPush, shouldAnimate)
            }
        }
    }

    function deepSelect(modelIndex, shouldPush) {
        if (!currentItem) {
            return
        }
        var indexesToSelect = []
        var ancestor = modelIndex
        var isChild = false
        while (ancestor && ancestor.valid) {
            indexesToSelect.push(ancestor)
            if (currentItem.model.hasDirectChild(ancestor)) {
                isChild = true
                break
            }
            ancestor = ancestor.parent
        }
        if (isChild) {
            for (var index = indexesToSelect.pop(); index; index = indexesToSelect.pop()) {
                if (indexesToSelect.length > 0) {
                    var childModel = createChildModelComponent(currentItem, currentItem.model, index.row)
                    push(
                        stackViewDelegate,
                        {
                            model: childModel,
                            name: currentItem.model.data(index),
                        },
                        StackView.Immediate
                    )
                } else {
                    selectIndexInDelegate(index, shouldPush)
                }
            }
        } else {
            while (parentItem) {
                var found = parentItem.model.hasDirectChild(modelIndex)
                pop(found ? StackView.Transition : StackView.Immediate)
                if (found) {
                    selectIndexInDelegate(modelIndex, shouldPush)
                    break
                }
            }
        }
    }

    onBusyChanged: {
        if (!busy) {
            if (queuedSelectionInfo.index !== null) {
                selectIndexInDelegate(
                    queuedSelectionInfo.index,
                    queuedSelectionInfo.push,
                    queuedSelectionInfo.shouldAnimate
                )
                queuedSelectionInfo.index = null
                queuedSelectionInfo.push = false
                queuedSelectionInfo.shouldAnimate = true
            }
        }
    }

    NumberAnimation {
        target: stackView
        property: "spinnerRotation"
        from: 0
        to: 360
        loops: Animation.Infinite
        duration: 1500
        running: stackView.fetchCount > 0
    }

    AIRFont {
        id: rowDisplayFont
        pointSizeF: Planck.getProperty("/GUI/SongListLayoutStyle").translator.string === "Standard" ? 18 : 24
        family: root.robotoRegularFontLoader.name
    }

    onCurrentItemChanged: {
        if (currentItem &&
            !currentItem.activeFocus &&
            breadcrumbView.visible &&
            !root.dialogOpen &&
            breadcrumbView.isCurrentFocusArea) {
            currentItem.forceActiveFocus()
        }
    }

    Component {
        id: stackViewDelegate

        AIRTouchList {
            id: contentView
            objectName: "BreadcrumbViewList"

            width: stackView.width
            height: stackView.height

            rowHeight: listItemHeight
            selectedRowHeight: rowHeight
            rowSpacing: 0

            dragHandle: dragPlaceholder
            itemDragEnabled: editMode && !isStemsList
            itemDropEnabled: editMode
            dropIndicator: Rectangle {
                objectName: "DropIndicator"
                color: "transparent"
                border {
                    width: 2
                    color: Style.icon02Color
                }
            }
            dropTargetKey: "collections"

            property int draggedRowIndex: -1

            property string modelId
            property var childModels: []
            property bool isScrollingPage: false
            readonly property bool isScrolling: isScrollingPage || movingVertically

            readonly property real delegateHeight: 67

            property bool heightInitialized: false

            currentRowIndex: breadcrumbView.defaultIndex
            onCurrentRowIndexChanged: {
                positionViewAtIndex(currentRowIndex)
                updateHasChildren()
            }
            currentRowIndexSetPolicy: ItemSelectionModel.Clear | ItemSelectionModel.SelectCurrent
            defaultRowIndex: breadcrumbView.defaultIndex
            onLowestVisibleRowIndexChanged: {
                breadcrumbView.lowestVisibleRowIndex = lowestVisibleRowIndex
            }

            readonly property QtObject pScrollPage: Planck.getProperty("/Qml/ControlFocus/ShiftIndex")
            Connections {
                target: contentView.pScrollPage.translator
                function onStateChanged() {
                    if (contentView.visible && stackView.activeFocus) {
                        contentView.scrollPage(contentView.pScrollPage.translator.value < 0, true)
                    }
                }
            }

			property string name
			property string path
			property int scModelRev: 0
			Connections {
				target: contentView.model
				ignoreUnknownSignals: true
				function onDataChanged() { contentView.scModelRev++ }
				function onRowsInserted() { contentView.scModelRev++ }
				function onRowsRemoved() { contentView.scModelRev++ }
				function onModelReset() { contentView.scModelRev++ }
			}
			readonly property int scVisibleRows: {
				void contentView.scModelRev
				if (!breadcrumbView.isStreamingContent || root.scScope === "tidal" || contentView.StackView.index !== 0 || !contentView.model) return contentView.rowCount
				const hidden = root.scScope === "netease" ? ["Featured", "Genres", "Moods", "TIDAL Rising", "Tidal Rising"] : ["My Collection", "Featured", "Genres", "Moods", "TIDAL Rising", "Tidal Rising"]
				const roles = contentView.model.roles ? contentView.model.roles() : null
				const dispRole = roles && roles.display !== undefined ? roles.display : 0
				let n = contentView.rowCount
				while (n > 0) {
					const entryLabel = String(contentView.model.data(contentView.model.index(n - 1, 0), dispRole) || "")
					if (hidden.indexOf(entryLabel) < 0) break
					n--
				}
				return n
			}
			onScVisibleRowsChanged: if (scVisibleRows > 0 && currentRowIndex >= scVisibleRows) currentRowIndex = scVisibleRows - 1

            readonly property string currentId: model &&
            currentRowIndex >= 0 &&
            model.data(model.index(currentRowIndex, 0), 0)
                ? model.data(model.index(currentRowIndex, 0), 0)
                : ""
            readonly property string currentTitle: {
                if (model && currentRowIndex >= 0 && model.roles) {
                    var roles = model.roles()

                    if (roles.display != undefined) {
                        var data = model.data(model.index(currentRowIndex, 0), roles.display)
                        return data ? data : ""
                    }
                }
                return currentId
            }
            readonly property string currentPath: currentId.length ? path + "\x01" + currentId : path

            readonly property bool isFetching: model && model.isFetching
            readonly property bool isStemsList: {
                if (model && currentRowIndex >= 0 && model.roles) {
                    var roles = model.roles()
                    if (roles.typeRole != undefined) {
                        return (
                            model &&
                            model.data(model.index(currentRowIndex, 0), roles.typeRole) === ListsModel.Stemslist
                        )
                    }
                }
                return false
            }
            readonly property bool hasChildren: hasChildrenValue
            property bool hasChildrenValue: false

            function updateHasChildren() {
                if (model && currentRowIndex >= 0 && model.roles) {
                    var roles = model.roles()
                    if (roles.hasChildren != undefined) {
                        var data = model.data(model.index(currentRowIndex, 0), roles.hasChildren)
                        hasChildrenValue = data != undefined ? data : false
                        return
                    }
                }
                hasChildrenValue = false
            }

            Component.onCompleted: updateHasChildren()

            Connections {
                target: model
                ignoreUnknownSignals: true
                function onDataChanged() {
                    updateHasChildren()
                }
            }

            function checkLazyLoad() {
                if (contentY + height >= contentHeight - 100) {
                    if (!breadcrumbView.isStreamingContent ||
                        !model.sourceModel.canLazyLoadMore(model.sourceParentIndex)) {
                        return
                    }

                    if (model.sourceModel.isLazyLoading(model.sourceParentIndex)) {
                        return
                    }

                    Planck.librarianController.streamingInterfaceController.fetchMore(
                        model.sourceModel.lastLazyLoadAction(model.sourceParentIndex),
                        rowCount,
                        model.sourceParentIndex
                    )
                }
            }

            Connections {
                enabled: breadcrumbView.isStreamingContent && model && model.sourceModel
                target: model.sourceModel
                ignoreUnknownSignals: true
                function onCanLazyLoadMoreChanged() {
                    checkLazyLoad()
                }
            }

            onContentYChanged: {
                checkLazyLoad()
            }

            onVisibleChanged: {
                if (!visible) {
                    heightInitialized = false
                }
            }
            onHeightChanged: {
                if (!heightInitialized && height > 0) {
                    heightInitialized = true
                    positionViewAtIndex(currentRowIndex)
                }
            }

            onModelChanged: {
                checkLazyLoad()
                updateHasChildren()
            }

            onIsFetchingChanged: {
                if (isFetching) {
                    stackView.fetchCount++
                } else {
                    stackView.fetchCount--
                }
            }

            Component.onDestruction: {
                if (isFetching) {
                    stackView.fetchCount--
                }
                breadcrumbView.stackviewContentDestroyed()
            }

            Keys.onPressed: event => {
                if (!breadcrumbView.controllerNavigationEnabled) {
                    return
                }

                if (event.key === Qt.Key_Up && currentRowIndex === 0) {
                    breadcrumbView.keyPressedForSelection()
                    currentRowIndex = -1
                } else if (
                    (event.key === Qt.Key_Enter || event.key === Qt.Key_Return || event.key === Qt.Key_Right) &&
                    breadcrumbView.currentItemChildModel
                ) {
                    breadcrumbView.push()
                } else if (event.key === Qt.Key_PageUp) {
                    if (currentRowIndex === 0) {
                        breadcrumbView.keyPressedForSelection()
                        currentRowIndex = -1
                    } else {
                        scrollPage(true, true)
                    }
                } else if (event.key === Qt.Key_PageDown) {
                    scrollPage(false, true)
                } else if (event.key === Qt.Key_Home) {
                    breadcrumbView.keyPressedForSelection()
                    if (currentRowIndex === 0) {
                        currentRowIndex = -1
                    } else {
                        currentRowIndex = 0
                    }
                } else if (event.key === Qt.Key_End) {
					breadcrumbView.keyPressedForSelection()
					currentRowIndex = Math.max(0, scVisibleRows - 1)
                }
            }

            Keys.onUpPressed: {
                if (currentRowIndex === 0 && !breadcrumbView.canSelectHeader) {
                    return
                }

                if (breadcrumbView.controllerNavigationEnabled) {
                    breadcrumbView.keyPressedForSelection()
                    currentRowIndex--
                }
            }

            Keys.onDownPressed: {
                if (breadcrumbView.controllerNavigationEnabled) {
					breadcrumbView.keyPressedForSelection()
					if (currentRowIndex + 1 < scVisibleRows) currentRowIndex++
                }
            }

            Keys.onLeftPressed: {
                if (breadcrumbView.controllerNavigationEnabled) {
                    breadcrumbView.navigateToUpperLevel()
                    if (stackView.depth > 1) {
                        breadcrumbView.pop()
                    } else {
                        currentRowIndex = -1
                    }
                }
            }

            Connections {
                target: model
                function onRowsRemoved(parent, first, last) {
                    contentView.childModels.splice(first, last - first + 1)
                    if (rowCount === 0 && breadcrumbView.popEmptyFolders) {
                        breadcrumbView.pop()
                    }
                }
            }
            Connections {
                target: model
                function onRowsInserted(parent, first, last) {
                    contentView.childModels = []
                }
                enabled: breadcrumbView.editMode
            }

            Connections {
                target: breadcrumbView
                function onShowAddedHint(index, toStems) {
                    let localIndex = model.mapFromSource(index)
                    if (localIndex.valid) {
                        let y = contentView.getRowYPosition(index.row)
                        if (y >= 0.0) {
                            addedHint.color = toStems ? Qt.darker(Style.systemBlue01Color, 1.2) : Style.active01Color
                            addedHint.showAt(y)
                        }
                    }
                }
            }

            AddedHint {
                id: addedHint
                z: 2
                width: contentView.width
                height: contentView.rowHeight
                font: addedFont.font

                AIRFont {
                    id: addedFont
                    family: root.robotoMediumFontLoader.name
                    pointSizeF: 24
                }
            }

            rowDelegate: BreadcrumbViewListEntryDelegate {
                id: breadcrumbViewListEntryDelegate
				objectName: "Browser_Collection_StackView_ViewDelegate"
				readonly property bool scHidden: breadcrumbView.isStreamingContent && root.scScope !== "tidal" && contentView.StackView.index === 0 && !!modelData && (root.scScope === "netease" ? ["Featured", "Genres", "Moods", "TIDAL Rising", "Tidal Rising"] : ["My Collection", "Featured", "Genres", "Moods", "TIDAL Rising", "Tidal Rising"]).indexOf(modelData.display) >= 0
				opacity: scHidden ? 0 : 1
                titleFont: displayFont
                title: {
                    if (modelData && modelData.display) {
                        if (breadcrumbView.showTrackCounts) {
                            if (modelData.trackCount && childModel) {
                                return modelData.display + " (" + childModel.childRowCount + ")"
                            }
                        } else if (breadcrumbView.showSublistCounts &&
                            modelData.isFolder &&
                            modelData.sublistCount !== undefined) {
                            return modelData.display + " (" + modelData.sublistCount + ")"
                        }
						return breadcrumbView.isStreamingContent && contentView.StackView.index === 0 ? root.scT(modelData.display) : modelData.display
					}
					return ""
                }
                subText: {
                    if (typeof modelData.subText === "string") {
                        return modelData.subText
                    } else {
                        return ""
                    }
                }
                specialFlags: modelData.specialFlags ? modelData.specialFlags : 0
                isSmartlist: modelData.typeRole === ListsModel.Smartlist
                isStemslist: modelData.typeRole === ListsModel.Stemslist
                isTidalOfflinePlaylist: modelData.typeRole === ListsModel.TidalOfflinePlaylist
                bankTag: modelData.bankTag ? modelData.bankTag : 0
                iconImage: modelData.iconImage ? modelData.iconImage : ""
                iconAdjustsForDayMode: !!modelData.iconAdjustsForDayMode
                hasChildren: breadcrumbView.hasChildModel
                    ? childModel && childModel.hasChildren
                    : modelData && modelData.hasChildren !== undefined
                      ? modelData.hasChildren
                      : false

                readonly property string path: contentView.path + "\x01" + modelData.id

                isCurrentTrackCollection: {
                    if (breadcrumbView.editMode) {
                        breadcrumbView.currentListModel &&
                            path == breadcrumbView.currentTracklistPath &&
                            breadcrumbView.isEditingSource
                    } else {
                        isCurrentRow
                    }
                }

                dragKeys: typeof breadcrumbView.itemDragKeys === "function" ? [] : breadcrumbView.itemDragKeys
                dropKeys: typeof breadcrumbView.itemDropKeys === "function" ? undefined : breadcrumbView.itemDropKeys

				enabled: !stackView.busy && !scHidden
				isDragged: rowIndex === contentView.draggedRowIndex && rowIndex > -1
                onDrop: (info, handle) => {
                    info.targetIndex = childModel.sourceParentIndex
                    info.containsFiles = !!handle.origin.showsFileList
                    breadcrumbView.dropped(info)
                }

                animateBackground: !contentView.isScrolling

                childModel: {
                    if (rowIndex == -1) {
                        null
                    } else {
                        var newChildModel
                        if (modelData.subModel !== undefined && modelData.subIndex !== undefined) {
                            newChildModel = breadcrumbView.createChildModelComponentWithSubModel(
                                contentView,
                                modelData.subModel,
                                modelData.subIndex
                            )
                        } else {
                            newChildModel = breadcrumbView.createChildModelComponent(
                                contentView,
                                contentView.model,
                                rowIndex
                            )
                        }

                        if (newChildModel.canFetchMore(newChildModel.index(-1, -1))) {
                            newChildModel.fetchMore(newChildModel.index(-1, -1))
                        }
                        contentView.childModels[rowIndex] = newChildModel
                        newChildModel
                    }
                }

                onChildModelChanged: {
                    if (typeof breadcrumbView.itemDropKeys === "function") {
                        breadcrumbViewListEntryDelegate.dropKeys = breadcrumbView.itemDropKeys(modelData)
                    }
                    if (typeof breadcrumbView.itemDragKeys === "function") {
                        breadcrumbViewListEntryDelegate.dragKeys = breadcrumbView.itemDragKeys(modelData)
                    }
                }

                property bool clickedOnce: false
                onIsCurrentRowChanged: {
                    if (!isCurrentRow) {
                        clickedOnce = false
                    } else if (!pressed) {
                        clickedOnce = true
                    }

                    if (isCurrentRow && isInFocus && visible && !stackView.isSelectingDevice) {
                        const currentDevicePath = Planck.librarianController.devicesController.getCurrentDevicePath()
                        const databaseUuid =
                            Planck.librarianController.devicesController.getDatabaseUuid(currentDevicePath)
                        rememberLocation.registerDatabaseUuidWithPlaylistPath(
                            path,
                            databaseUuid,
                            rememberLocationViewId
                        )
                    }
                }

                onVisibleChanged: {
                    if (isCurrentRow && isInFocus && visible && stackViewDelegate.isRememberLocationViewReloaded) {
                        const currentDevicePath = Planck.librarianController.devicesController.getCurrentDevicePath()
                        const databaseUuid =
                            Planck.librarianController.devicesController.getDatabaseUuid(currentDevicePath)
                        rememberLocation.registerDatabaseUuidWithPlaylistPath(
                            path,
                            databaseUuid,
                            rememberLocationViewId
                        )
                    }
                }

                onDragStarted: {
                    dragPlaceholder.payload = childModel.sourceParentIndex
                    dragPlaceholderText.text = title
                    contentView.draggedRowIndex = rowIndex
                }

                onClicked: {
                    breadcrumbView.itemClicked(breadcrumbViewListEntryDelegate)
                    forceActiveFocus()
                    if (shouldEnterCurrentItem || breadcrumbView.browseBehavior === "Open" || clickedOnce) {
                        push()
                    } else {
                        clickedOnce = true
                    }
                }

                onPressedChanged: {
                    if (pressed) {
                        breadcrumbView.itemPressed()
                    }
                }

                isInFocus: breadcrumbView.isCurrentFocusArea

                onPush: {
                    if (contentView.currentRowIndex !== index) {
						contentView.currentRowIndex = index
					}
					breadcrumbView.push()
					Qt.callLater(function() {
						if(!breadcrumbView.visible || !breadcrumbView.isCurrentFocusArea || root.dialogOpen || root.messageBoxOpen) return
						const item = planckQuickView.activeFocusItem
						if(item && item.inputMethodHints !== undefined) return
						breadcrumbView.forceActiveFocus()
					})
				}

                spinnerRotation: stackView.spinnerRotation

                swipeLeftAction: AIRTouchListSwipeAction {
                    y: breadcrumbViewListEntryDelegate.background.y
                    height: breadcrumbViewListEntryDelegate.background.height

                    readonly property bool isHistorylist: breadcrumbView.model ===
                        Planck.librarianController.devicesController.selectedDeviceHistorylistsModel
                    enabled: breadcrumbView.editMode &&
                        !(isHistorylist && modelData.isFolder) &&
                        !breadcrumbViewListEntryDelegate.isStemslist &&
                        !breadcrumbViewListEntryDelegate.isTidalOfflinePlaylist

                    actionColor: Style.systemRed01Color

                    textSwipeValid: ["Remove"]
                    textCommitValid: "Removed"
                    textFont: actionFont.font
                    property var preCommitCallback: null

                    preCommitFunc: function (callback) {
                        preCommitCallback = callback
                        var context = ""
                        if (breadcrumbViewListEntryDelegate.isSmartlist) {
                            context = "Smartlist"
                        } else if (
                            breadcrumbView.model ===
                            Planck.librarianController.devicesController.selectedDeviceCraylistModel
                        ) {
                            context = "Playlist"
                        } else if (isHistorylist) {
                            context = "History list"
                        } else {
                            // The only other removable list is Playlists.
                            if (modelData.isFolder) {
                                context = "Folder"
                            } else {
                                context = "Playlist"
                            }
                        }

                        let messageObject = {
                            id: "BreadcrumbStackViewRemoveItem",
                            type: Prompt.Warning,
                            message: `Удалить ${context} «${breadcrumbViewListEntryDelegate.title}»?`,
                            options: Prompt.No | Prompt.Yes,
                        }
                        let prompt = PlanckGUI.views.prompts.post(messageObject)
                        prompt.finished.connect(role => {
                            switch (role) {
                                case Prompt.AcceptRole:
                                    preCommitCallback(true)
                                    break
                                case Prompt.RejectRole:
                                    preCommitCallback(false)
                            }
                        })
                    }

                    onCommitAnimated: swipedLeft(breadcrumbViewListEntryDelegate.childModel.sourceParentIndex)
                }

                swipeRightAction: AIRTouchListSwipeAction
                {
                y: breadcrumbViewListEntryDelegate.background.y
                height: breadcrumbViewListEntryDelegate.background.height

                enabled: breadcrumbView.editMode &&
                    breadcrumbView.model == Planck.librarianController.devicesController.selectedDeviceCraylistModel &&
                    !breadcrumbViewListEntryDelegate.isStemslist &&
                    !breadcrumbViewListEntryDelegate.isTidalOfflinePlaylist
                actionColor: Style.active01Color

                textSwipeValid: ["Rename"]
                textCommitValid: "Renamed"
                textFont: actionFont.font
                property var preCommitCallback: null
                property Item renameDialog: null
                Connections {
                    target: renameDialog
                    function onDone(text) {
                        preCommitCallback(false)
                        Planck.librarianController.craylistController.renameList(
                            currentModelIndex,
                            renameDialog.field.text,
                            breadcrumbViewListEntryDelegate.isSmartlist
                        )
                    }
                    function onDelayedClose() {
                        preCommitCallback(false)
                    }
                }

                preCommitFunc: function (callback) {
                    preCommitCallback = callback

                    renameDialog = root.openDialogWithProperties(
                        Qt.resolvedUrl("../../../../Items/MessageBoxes/TextInputDialog.qml"),
                        false,
                        null,
                        {
                            objectName: "RenameSmartlistDialog",
                            "field.title": breadcrumbViewListEntryDelegate.isSmartlist
                                ? "Rename Smartlist"
                                : "Rename Playlist",
                            "field.label": "name",
                            "field.text": breadcrumbViewListEntryDelegate.title,
                            "field.doneButtonTitle": "Rename",
                            "field.validator": function (text) {
                                return text.trim() !== ""
                            },
                        }
                    )
                }

                onCommitAnimated: swipedRight(breadcrumbViewListEntryDelegate.childModel.sourceParentIndex)
            }

            onIsFetchingChanged: {
                if (isFetching) {
                    stackView.fetchCount++
                } else {
                    stackView.fetchCount--
                }
            }
            Component.onDestruction: {
                if (isFetching) {
                    stackView.fetchCount--
                }
            }
        }

        Component {
            id: scrollBar
            ScrollBar {
                delegate: contentView
                parent: contentView
            }
        }

        Loader {
            sourceComponent: scrollBar
            active: showScrollBar
        }
    }
}
}
