import QtQuick 2.15
import Planck 1.0
import EngineOS.UI.Style 1.0
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.12
import UIKit.Icons 1.0
import UIKit.Elements 1.0

Control {
    required property StartupPopupNotifier notifier
    required property NewFeaturePopupViewInterface view

    visible: view.visible

    id: popup

    background: ColoredImage {
        source: view.backgroundImage
        useOriginal: true
    }

    contentItem: ColumnLayout {
        spacing: 16

        Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter

        Spacer {}

        ColoredImage {
            source: view.icon
            color: Style.iconStaticBrightColor
            Layout.alignment: Qt.AlignHCenter
        }

        Text {
            text: view.title
            font: Style.fontAdvertising
            color: Style.fontStaticBrightColor
            horizontalAlignment: Text.AlignHCenter

            Layout.alignment: Qt.AlignHCenter
        }

        Text {
            text: view.message
            font: Style.fontTitle
            color: Style.fontStaticBrightColor
            horizontalAlignment: Text.AlignHCenter

            Layout.alignment: Qt.AlignHCenter
        }

        Spacer {}

        SecondaryButton {
            id: actionButton
            objectName: "ActionButton"
            implicitWidth: 176
            implicitHeight: 64
            labelText: view.buttonText
            labelFont: Style.fontH0
            visible: view.hasActionButton
            Layout.alignment: Qt.AlignHCenter
            foregroundColor: {
                if (actionButton.down) {
                    Style.fontStaticBrightColor
                } else {
                    Style.fontStaticDarkColor
                }
            }
            backgroundColor: {
                if (actionButton.down) {
                    Style.fontStaticDarkColor
                } else {
                    Style.iconStaticBrightColor
                }
            }

            onClicked: {
                notifier.close()
                view.onActioned()
            }
        }

        SecondaryButton {
            id: dismissButton
            objectName: "DismissButton"
            implicitHeight: 64
            Layout.alignment: Qt.AlignHCenter
            labelText: (Math.scI18n ? Math.scI18n.t("Закрыть") : "Закрыть")
            labelFont: Style.fontH2
            backgroundColor: "transparent"
            foregroundColor: {
                if (dismissButton.down) {
                    Style.fontStaticDarkColor
                } else {
                    Style.fontStaticBrightColor
                }
            }
            onClicked: {
                notifier.close()
                view.onDismissed()
            }
        }
    }
}
