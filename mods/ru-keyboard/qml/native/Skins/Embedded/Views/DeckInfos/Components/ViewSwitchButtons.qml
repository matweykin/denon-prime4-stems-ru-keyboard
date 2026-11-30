import QtQuick 2.0
import airQuick 1.0
import StateMap 1.0
import Planck 1.0
import EngineOS.UI.Style 1.0

import Embedded
import "../../Items"

Row {
    spacing: 4
    readonly property real buttonWidth: width / 2 - spacing / 2

    AIRFont {
        id: buttonFont
        pointSizeF: Config.device.isJC11 ? 16 : 20
        family: root.robotoRegularFontLoader.name
    }

    ViewSwitchButton {
        width: parent.buttonWidth
        height: parent.height
        prop: Planck.getProperty("/GUI/ShowBrowseView")
        onClicked: prop.translator.state = !prop.translator.state

        Text {
            anchors.centerIn: parent
            font: buttonFont.font
            text: (Math.scI18n ? Math.scI18n.t("ФОНОТЕКА") : "ФОНОТЕКА")
            color: parent.buttonActive ? Style.surface02Color : Style.font02Color //this seems like a bug in waiting
            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }
        }
    }

    ViewSwitchButton {
        width: parent.buttonWidth
        height: parent.height
        prop: Planck.getProperty("/GUI/ShowBrowseView")
        buttonActive: pressed
        onClicked: {
            prop.translator.state = true
            pSongEditMode.translator.state = false

            if (pCollectionCategories.translator.string === CollectionCategoryStreaming) {
                pCollections.translator.string = CollectionNameStreamingSearch
            } else {
                pCollections.translator.string = CollectionNameSearch
            }

            pFocusArea.translator.string = FocusAreaSearchField
            pSearch.translator.state = true
        }

        readonly property QObjProperty pSongEditMode: Planck.getProperty("/Client/Librarian/SongEditMode")
        readonly property QObjProperty pCollections: Planck.getProperty("/Client/Librarian/Collections")
        readonly property QObjProperty pCollectionCategories: Planck.getProperty(
            "/Client/Librarian/CollectionCategories"
        )
        readonly property QObjProperty pFocusArea: Planck.getProperty("/Qml/ControlFocus/FocusArea")
        readonly property QObjProperty pSearch: Planck.getProperty("/Client/Librarian/Search")

        Row {
            anchors.centerIn: parent
            spacing: 10

            ColoredImage {
                anchors.verticalCenter: parent.verticalCenter
                source: Qt.resolvedUrl("../../img/icon_search.png")
                color: parent.parent.pressed
                    ? Style.surface02Color
                    : Style.font02Color //this seems like a bug in waiting
                Behavior on color {
                    ColorAnimation {
                        duration: 225
                    }
                }
                width: 27
                height: 27
            }

            Text {
                font: buttonFont.font
                anchors.verticalCenter: parent.verticalCenter
                text: (Math.scI18n ? Math.scI18n.t("ПОИСК") : "ПОИСК")
                color: parent.parent.buttonActive
                    ? Style.surface02Color
                    : Style.font02Color //this seems like a bug in waiting
                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }
            }
        }
    }
}
