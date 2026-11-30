import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0

Control {
    id: control
    objectName: "ProfileIdCard"

    property color backgroundColor: Style.surface03Color
    property url source: ""
    property string imageSource: ""
    property int iconWidth: 36
    property int iconHeight: 36

    property string text: ""
    property int textFontSize: 15
    property int maxTextWidthInPixels: 240
    property color color: Style.font02Color
    property int elide: Text.ElideNone

    property color borderColor: Style.surface02Color

    property bool imageVisible: true
    property bool textVisible: true
    property bool dividerVisible: true
    property bool contextVisible: true

    signal contextButtonTapped()
    signal tapped()

    implicitWidth: Math.max(
        implicitBackgroundWidth + leftInset + rightInset,
        implicitContentWidth + leftPadding + rightPadding
    )
    implicitHeight: Math.max(
        implicitBackgroundHeight + topInset + bottomInset,
        implicitContentHeight + topPadding + bottomPadding
    )

    topInset: 0
    bottomInset: 0
    leftInset: 0
    rightInset: 0
    padding: 0
    horizontalPadding: 0
    verticalPadding: 0
    leftPadding: 2
    rightPadding: 2
    topPadding: 2
    bottomPadding: 2

    spacing: 12

    focus: false
    focusPolicy: Qt.NoFocus
    activeFocusOnTab: false
    hoverEnabled: true

    contentItem: Item {
        implicitHeight: Math.max(control.iconHeight, context.implicitHeight, text1.contentHeight)
        implicitWidth: computeImplicitWidth()

        function computeImplicitWidth() {
            let cummulativeWidth = 0

            if (image.visible) cummulativeWidth += control.iconWidth + card.spacing
            if (text1.visible) {
                const textWidth = Math.min(
                    Math.max(text1Metrics.tightBoundingRect.width, 0),
                    control.maxTextWidthInPixels
                )
                cummulativeWidth += textWidth + card.spacing + 14
            }
            if (divider.visible) cummulativeWidth += divider.width + card.spacing
            if (context.visible) cummulativeWidth += context.Layout.preferredWidth

            return Math.max(Math.ceil(cummulativeWidth), 90)
        }

        TextMetrics {
            id: text1Metrics
            font: text1.font
            text: control.text
            elide: control.elide
            elideWidth: control.maxTextWidthInPixels
        }

        RowLayout {
            id: card
            anchors.fill: parent
            spacing: control.spacing

            TapHandler {
                onTapped: control.tapped()
            }

            Component {
                id: roundImage
                RoundImage {
                    source: control.imageSource
                    onImageLoadFailure: {
                        control.imageSource = ""
                    }
                }
            }

            Component {
                id: roundColoredImage
                RoundColoredImage {
                    source: control.source
                }
            }

            Loader {
                id: image
                Layout.preferredWidth: control.iconWidth
                Layout.preferredHeight: control.iconHeight
                Layout.alignment: Qt.AlignVCenter

                visible: control.imageVisible
            }

            states: [
                State {
                    name: "coloredImage"
                    when: imageSource === ""
                    PropertyChanges {
                        target: image
                        sourceComponent: roundColoredImage
                    }
                },
                State {
                    name: "image"
                    when: imageSource !== ""
                    PropertyChanges {
                        target: image
                        sourceComponent: roundImage
                    }
                }
            ]

            Label {
                id: text1
                objectName: "ProfileUsername"
                Layout.fillWidth: true
                Layout.fillHeight: true

                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                color: control.color
                font.pixelSize: control.textFontSize
                text: text1Metrics.elidedText

                visible: control.textVisible
            }

            Rectangle {
                id: divider
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: 27
                Layout.preferredWidth: 2
                color: Style.surface04Color

                visible: control.dividerVisible
            }

            Button {
                id: context
                objectName: "ProfileLogOutButton"
                text: (Math.scI18n ? Math.scI18n.t("Выйти") : "Выйти")
                Layout.preferredHeight: control.iconHeight
                Layout.preferredWidth: 64
                Layout.rightMargin: 12
                font: Style.fontH3

                visible: control.contextVisible

                onClicked: contextButtonTapped()
            }
        }
    }

    background: Rectangle {
        radius: height / 2
        border.color: control.borderColor
        border.width: 2
        color: control.backgroundColor
    }
}
