import QtQuick 2.0
import airQuick 1.0
import StateMap 1.0
import Planck 1.0
import "../../../../Items"
import "../../../../Items/Base"

SlideDialog {
    id: sortMenuDialog
    anchors.fill: parent

    property var roles

    property real rowHeight
    property real rowWidth
    property real menuSpacing
    property int sortOrder
    property var titleRoleMap: ({})
    property string sortRole: ""
    property AbstractCollectionController collectionController
    property var sortRow: null
    property SortControllerInterface sortController: PlanckGUI.views.sortController

    property var menuRoles: {
        const result = [
            "song",
            "bpm",
            "artist",
            "key",
            "rating",
            "length",
            "year",
            "dateImported",
            "genre",
            "comment",
            "playOrder",
        ]
        return result
    }
    property bool hybridMode: false

    bodyMargins: menuSpacing
    slideFromLeft: false

    readonly property bool inBrowseView: Planck.getProperty("/GUI/ShowBrowseView").translator.state
    onInBrowseViewChanged: onScreen = false

    body: Item {
        id: frame
        width: sortMenuDialog.rowWidth
        implicitHeight: childrenRect.height
        height: implicitHeight > 0 ? implicitHeight : 500

        Grid {
            id: grid
            anchors.right: parent.right
            width: parent.width - menuSpacing

            columns: 2
            spacing: menuSpacing

            Repeater {
                id: buttons
                objectName: "SortMenuRepeater"
                // We could use Object.keys but that sorts them alphabetically.
                model: roles ? roles : menuRoles

                UnderlinedButton {
                    id: cell
                    objectName: `SortMenu_Button_${text}`
                    width: (grid.width - grid.spacing) / 2
                    height: rowHeight
                    text: titleRoleMap[cell.role] ? titleRoleMap[cell.role] : "ОШИБКА"
                    active: role === sortRole
                    visible: role !== "other"
                    property string role: modelData

                    onClicked: {
                        if (hybridMode && sortController) {
                            const willBeAscending = sortOrder === Qt.AscendingOrder
                            sortController.updateSortOrder(cell.role, willBeAscending)
                        }

                        if (sortRow && sortRow.isStreamingProviderWithSort) {
                            sortRow.sortRole = cell.role
                        }
                        collectionController.sortColumn(cell.role, sortOrder, false)
                        onScreen = false
                    }
                }
            }
        }
    }
}
