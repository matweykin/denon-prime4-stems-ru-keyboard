import QtQuick 2.0
import airQuick 1.0
import EngineOS.UI.Style 1.0
import "../"
import "../MessageBoxes"

MouseArea {
    id: button
    objectName: "Browser_CreateCollection_Button"
    property alias label: title.text
    property var controller
    property bool createsFolders: false
    property string collectionType

    property string createText: {
        if (collectionType == "Craylist") {
            ;("Create Playlist")
        } else {
            "Create %1".arg(collectionType)
        }
    }
    property string placeholderText: {
        if (collectionType == "Craylist") {
            ;("New Playlist")
        } else {
            "New %1".arg(collectionType)
        }
    }

    property alias backgroundColor: background.color

    signal collectionAdded()

    height: 65

    onPressed: forceActiveFocus()
    onClicked: root.openDialogComponent(dialog)

    AIRFont {
        id: titleFont
        pointSizeF: 22
        family: root.robotoRegularFontLoader.name
    }

    Rectangle {
        id: background
        anchors.fill: parent
        color: button.pressed ? Style.disabled01Color : Style.surface03Color
        Behavior on color {
            ColorAnimation {
                duration: 50
            }
        }
    }

    readonly property Component dialog: TextInputDialog {
        id: dialogComponent
        objectName: "Browser_CreateCollection_Dialog"
        field.title: createText
        field.label: (Math.scI18n ? Math.scI18n.t("Название") : "Название")
        field.text: ""
        field.placeholder: placeholderText
        field.doneButtonTitle: "Create"
        field.validator: function (text) {
            return text.trim() !== ""
        }
        onDone: text => {
            if (collectionType == "Craylist") {
                controller.createList(currentListModel.sourceParentIndex, text)
            } else {
                controller.createListInCurrentPath(text, createsFolders)
                collectionAdded()
            }
        }
    }

    Row {
        spacing: 20
        anchors {
            fill: parent
            leftMargin: 15
            rightMargin: 10
        }

        ColoredImage {
            anchors.verticalCenter: parent.verticalCenter
            width: 25
            height: 25
            source: Qt.resolvedUrl("img/icon_navPlus.png")
            color: title.color
        }

        Text {
            id: title
            text: createText
            anchors.verticalCenter: parent.verticalCenter
            color: Style.font02Color
            font: titleFont.font
        }
    }
}
