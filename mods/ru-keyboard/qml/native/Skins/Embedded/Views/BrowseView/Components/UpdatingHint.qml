import QtQuick 2.5
import airQuick 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0

Rectangle {
    width: 154
    height: 46
    y: -5
    anchors.horizontalCenter: parent.horizontalCenter
    z: 1
    color: Style.systemBlue01Color
    radius: 5
    antialiasing: true
    opacity: show ? 1 : 0
    visible: !forceHide && opacity > 0
    property alias text: label.text

    property bool show: false
    property bool showSearching: false
    property bool forceHide: false

    readonly property QObjProperty pSearchString: Planck.getProperty("/Client/Librarian/Collection/Search")
    readonly property string searchString: pSearchString && pSearchString.translator
        ? pSearchString.translator.string
        : ""

    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation {
                duration: 500
            }
            NumberAnimation {}
        }
    }

    Text {
        id: label
        anchors {
            centerIn: parent
            verticalCenterOffset: 2.5
        }

        readonly property bool showSearching: parent.showSearching ||
            (searchString.length > 0 &&
                !Planck.librarianController.collectionController.isCurrentCollectionResortingPrevious)

        text: showSearching ? (Math.scI18n ? Math.scI18n.t("ПОИСК…") : "ПОИСК…") : (Math.scI18n ? Math.scI18n.t("ОБНОВЛЕНИЕ") : "ОБНОВЛЕНИЕ")
        color: Style.font02Color
        font: updatingFont.font

        property AIRFont updatingFont: AIRFont {
            family: root.robotoMediumFontLoader.name
            pointSizeF: 18.5
        }
    }
}
