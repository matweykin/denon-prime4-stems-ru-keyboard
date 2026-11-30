import QtQuick 2.15
import airQuick 1.0

import EngineOS.UI.Style 1.0
import "../"
import "../Base"

// A text input with related GUI elements:
// * Title
// * Label
// * The text input
// * Done and Cancel buttons
FocusScope {
    id: layout
    anchors.fill: parent

    property alias title: titleText.text
    property alias label: labelText.text
    property alias text: inputField.text
    property alias placeholder: inputField.placeholderText
    property alias cancelButtonTitle: cancelButton.text
    property alias doneButtonTitle: doneButton.text
    property alias optionComponent: optionLoader.sourceComponent

    property AIRFont titleFont: AIRFont {
        pointSizeF: 30
        family: root.robotoMediumFontLoader.name
        capitalization: Font.AllUppercase
    }
    property AIRFont labelFont: titleFont
    property AIRFont fieldFont: AIRFont {
        pointSizeF: 50
        family: root.robotoRegularFontLoader.name
    }
    property AIRFont buttonFont: titleFont

    property color accentColor: Style.active01Color
    property color titleColor: Style.font02Color
    property color neutralColor: Style.font01Color

    signal done(string text)
    signal cancelled()

    onActiveFocusChanged: inputField.focus = layout.activeFocus

    property var validator
    readonly property bool isValid: {
        if (validator && typeof validator === "function") {
            validator(text)
        } else {
            true
        }
    }

    Item {
        id: container
        anchors.fill: parent

        Text {
            id: titleText
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 32
            }
            visible: text != ""
            horizontalAlignment: Text.Center
            font: titleFont.font
            color: titleColor
        }

        Item {
            anchors {
                top: titleText.visible ? titleText.bottom : parent.top
                left: parent.left
                right: parent.right
                leftMargin: 120
                rightMargin: 120
            }

            Text {
                id: labelText
                anchors {
                    right: parent.right
                    left: parent.left
                }

                font: labelFont.font
                color: neutralColor
            }

            EmbeddedTextInput {
                id: inputField
                objectName: "EmbeddedTextInput"
                anchors {
                    top: labelText.bottom
                    topMargin: 12
                    left: parent.left
                    right: parent.right
                }
                height: 98
                fieldFont: layout.fieldFont.font
                backgroundColor: Style.surface04Color
                textColor: Style.font02Color
                placeholderColor: Style.disabled01Color
                selectionColor: Style.icon01Color
                selectedTextColor: Style.fontInverted02Color
                cursorColor: accentColor
                cursorWidth: 4
                onAccepted: {
                    if (layout.isValid) {
                        done(text)
                    }
                }
            }

            Flow {
                anchors {
                    top: inputField.bottom
                    topMargin: 46
                    left: PlanckGUI.views.isPortrait ? parent.left : undefined
                    right: parent.right
                }
                spacing: 48

                readonly property real buttonWidth: 256
                readonly property real buttonHeight: 98

                Item {
                    width: PlanckGUI.views.isPortrait ? parent.width : parent.buttonWidth * 2 - parent.spacing - 32
                    height: PlanckGUI.views.isPortrait ? 64 : parent.buttonHeight
                    visible: optionLoader.active

                    Loader {
                        id: optionLoader
                        anchors.centerIn: parent
                        active: sourceComponent !== null
                    }
                }

                Button {
                    id: cancelButton
                    objectName: "TextInputLayoutCancelButton"
                    font: buttonFont.font
                    text: (Math.scI18n ? Math.scI18n.t("Отмена") : "Отмена")
                    width: parent.buttonWidth
                    height: parent.buttonHeight
                    onClicked: cancelled()
                }

                Button {
                    id: doneButton
                    objectName: "TextInputLayoutAcceptButton"
                    font: buttonFont.font
                    text: (Math.scI18n ? Math.scI18n.t("Готово") : "Готово")
                    width: parent.buttonWidth
                    height: parent.buttonHeight
                    enabled: layout.isValid
                    opacity: enabled ? 1 : 0.4
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                        }
                    }
                    onClicked: done(layout.text)
                }
            }
        }
    }
}
