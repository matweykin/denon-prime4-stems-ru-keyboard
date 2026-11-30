import QtQuick 2.5
import QtQuick.Layouts 1.15
import StateMap 1.0
import Planck 1.0

import EngineOS.UI.Style 1.0
import UIKit.Icons 1.0 as Icons
import "../../../Items"

FocusScope {
    id: sidebar
    objectName: "Sidebar"

    readonly property QObjProperty pShowBrowseView: Planck.getProperty("/GUI/ShowBrowseView")
    readonly property QObjProperty pCollections: Planck.getProperty("/Client/Librarian/Collections")
    readonly property string collections: pCollections.translator.string // This is used by AT only
    readonly property QObjProperty pSidebarCollections: Planck.getProperty("/Client/Librarian/SidebarCollections")

    readonly property QObjProperty pCollectionCategories: Planck.getProperty("/Client/Librarian/CollectionCategories")
    readonly property string collectionCategory: pCollectionCategories.translator.string

    readonly property string providerName: Planck.librarianController.streamingInterfaceController.selectedProviderName

    readonly property QObjProperty pCurrentDeviceType: Planck.getProperty(
        "/Client/Librarian/DevicesController/CurrentDeviceType"
    )
    readonly property string currentDeviceType: pCurrentDeviceType.translator.string

    readonly property bool songEditMode: Planck.getProperty("/Client/Librarian/SongEditMode").translator.state

    readonly property QObjProperty pFocusArea: Planck.getProperty("/Qml/ControlFocus/FocusArea")
    readonly property string currentFocusArea: pFocusArea && pFocusArea.translator ? pFocusArea.translator.string : ""
    readonly property bool isCurrentFocusArea: currentFocusArea === FocusAreaCollectionNavigation

    readonly property int buttonHeight: 80
    readonly property int buttonImageHeight: 48

    readonly property bool isRemoteHostScreen: collections === CollectionNameRemoteHostScreenPlaylists

    onIsCurrentFocusAreaChanged: {
        if (!activeFocus && isCurrentFocusArea) {
            forceActiveFocus()
        }
    }

    onActiveFocusChanged: {
        if (activeFocus && currentFocusArea !== FocusAreaCollectionNavigation) {
            pFocusArea.translator.string = FocusAreaCollectionNavigation
        }
    }

    width: buttonHeight
    height: 100
    layer.enabled: true
    layer.smooth: true

    Rectangle {
        anchors.fill: parent
        color: Style.surface01Color
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 2
        SidebarButton {
            id: browserSource
            objectName: "Sidebar_SourceButton"
            readonly property string sourceIconUrl: PlanckGUI.views.sourceScreenView.iconUrl
            readonly property bool useOriginalIcon: PlanckGUI.views.sourceScreenView.useOriginalIcon
            width: sidebar.buttonHeight
            height: sidebar.buttonHeight
            enabled: !sidebar.songEditMode
            onPressed: forceActiveFocus()
            onClicked: PlanckGUI.views.sourceScreenView.onQuickSourceButtonClicked()
            iconItem: ColoredImage {
                source: browserSource.sourceIconUrl.indexOf("TIDAL") >= 0 && root.scScope ? root.scIcon(root.scScope) : browserSource.sourceIconUrl
                width: sidebar.buttonImageHeight
                height: sidebar.buttonImageHeight
                useOriginal: browserSource.useOriginalIcon || browserSource.sourceIconUrl.indexOf("TIDAL") >= 0
            }
            text: (Math.scI18n ? Math.scI18n.t("Источник") : "Источник")
        }

        ListView {
            id: listView
            objectName: "Sidebar_ListView"
            Layout.fillWidth: true
            Layout.fillHeight: true
            focus: true
            visible: !isRemoteHostScreen
            Keys.onUpPressed: pSidebarCollections.translator.unnormalized--
            Keys.onDownPressed: pSidebarCollections.translator.unnormalized++
            interactive: false
            model: StringListTranslatorPropertyModel {
                stateProperty: pSidebarCollections
            }
            currentIndex: pSidebarCollections.translator.index
            spacing: 2
            delegate: SidebarButton {
                objectName: "SideBarButton"
                readonly property bool isCurrent: display == sidebar.collections && pShowBrowseView.translator.state
                readonly property string title: display

                width: buttonHeight
                height: buttonHeight
                onPressed: forceActiveFocus()
                onClicked: {
                    if (!isCurrent) {
                        if (display) {
                            pCollections.translator.string = display
                        }

                        if (!sidebar.pShowBrowseView.translator.state) {
                            sidebar.pShowBrowseView.translator.state = true
                        }
                    }
                }

                readonly property Component playlistIcon: Icons.Playlist {}
                readonly property Component prepareIcon: Icons.Prepare {}
                readonly property Component folderIcon: Icons.Folder {}
                readonly property Component searchIcon: Icons.Search {}
                readonly property Component historyIcon: Icons.History {}

                iconItem: {
                    switch (display) {
                        case CollectionNameCraylist:
                        case CollectionNameStreamingPlaylists:
                            playlistIcon
                            break
                        case CollectionNamePreparelist:
                            prepareIcon
                            break
                        case CollectionNameFiles:
                        case CollectionNameStreamingFiles:
                            folderIcon
                            break
                        case CollectionNameSearch:
                        case CollectionNameStreamingSearch:
                            searchIcon
                            break
                        case CollectionNameHistory:
                            historyIcon
                            break
                        default:
                            null
                            break
                    }
                }

                text: {
                    switch (display) {
                        case CollectionNameStreamingPlaylists:
                        case CollectionNameCraylist:
                            "Плейлисты"
                            break
                        case CollectionNamePreparelist:
                            "Подготовка"
                            break
                        case CollectionNameFiles:
                        case CollectionNameStreamingFiles:
                            "Папка"
                            break
                        case CollectionNameSearch:
                        case CollectionNameStreamingSearch:
                            "Поиск"
                            break
                        case CollectionNameHistory:
						root.scT("History")
                            break
                        default:
                            ""
                            break
                    }
                }
                isActive: isCurrent
                sideBarHasFocus: sidebar.activeFocus
                enabled: !sidebar.songEditMode ||
                    !(
                        display === CollectionNameSearch ||
                        display === CollectionNamePreparelist ||
                        display === CollectionNameHistory ||
                        display === CollectionNameFiles ||
                        display === CollectionNameStreamingFiles
                    )
                showHighlight: true
            }
        }

        ListView {
            id: remoteHostScreenlistView
            objectName: "Sidebar_RemoteHostScreen_ListView"
            Layout.fillWidth: true
            Layout.fillHeight: true
            focus: true
            visible: isRemoteHostScreen
            interactive: false
            model: ListModel {
                ListElement {
                    name: "Playlists"
                }
            }
            Keys.onUpPressed: {
                if (currentIndex > 0) {
                    currentIndex--
                }
            }
            Keys.onDownPressed: {
                if (currentIndex < model.count - 1) {
                    currentIndex++
                }
            }
            currentIndex: 0
            spacing: 2
            delegate: SidebarButton {
                objectName: "SideBarButton"

                width: sidebar.buttonHeight
                height: sidebar.buttonHeight
                readonly property bool isCurrent: index === remoteHostScreenlistView.currentIndex &&
                    sidebar.pShowBrowseView.translator.state
                readonly property Component playlistIcon: Icons.Playlist {}
                readonly property Component prepareIcon: Icons.Prepare {}
                readonly property Component historyIcon: Icons.History {}
                onPressed: forceActiveFocus()
                onClicked: {
                    if (!isCurrent) {
                        remoteHostScreenlistView.currentIndex = index
                        if (!sidebar.pShowBrowseView.translator.state) {
                            sidebar.pShowBrowseView.translator.state = true
                        }
                    }
                }

                iconItem: {
                    switch (index) {
                        case 0:
                            playlistIcon
                            break
                        case 1:
                            prepareIcon
                            break
                        case 2:
                            historyIcon
                            break
                        default:
                            null
                            break
                    }
                }

                readonly property string title: model.name
                text: model.name
                isActive: isCurrent
                sideBarHasFocus: sidebar.activeFocus
                enabled: true
                showHighlight: true
            }
        }

        Rectangle {
            width: 56
            height: 2
            color: Style.surface03Color
            Layout.alignment: Qt.AlignBottom | Qt.AlignHCenter
            visible: togglePlaylistTreeButton.visible
        }

        SidebarButton {
            id: togglePlaylistTreeButton
            objectName: "TogglePlaylistTreeButton"
            Layout.alignment: Qt.AlignBottom
            width: sidebar.buttonHeight
            height: sidebar.buttonHeight
            onClicked: PlanckGUI.views.browseViewController.extendedTrackListEnabled =
                !PlanckGUI.views.browseViewController.extendedTrackListEnabled
            enabled: PlanckGUI.views.browseViewController.extendedTrackListButtonEnabled
            visible: !PlanckGUI.views.isPortrait && enabled

            readonly property Component extendTracklistOpenIcon: Icons.ExtendedTracklistOpen {
                color: togglePlaylistTreeButton.foregroundColor
            }
            readonly property Component extendTracklistCloseIcon: Icons.ExtendedTracklistClose {
                color: togglePlaylistTreeButton.foregroundColor
            }
            readonly property bool showOpenIcon: enabled &&
                PlanckGUI.views.browseViewController.extendedTrackListEnabled

            iconItem: showOpenIcon ? extendTracklistOpenIcon : extendTracklistCloseIcon
            foregroundColor: Style.icon02Color
            checked: !PlanckGUI.views.browseViewController.extendedTrackListEnabled
        }
    }
}
