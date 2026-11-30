import QtQuick 2.15
import QtQuick.Layouts 1.15

import EngineOS.UI.Style 1.0
import UIKit.Elements 1.0
import UIKit.Icons 1.0 as Icons

import Planck 1.0

import Embedded
import "Items"

Overlay {
    id: dialog
    objectName: "MixerMenu"

    property MixerMenuInterface controller: PlanckGUI.views.mixerMenu
    readonly property MixerMenuPageBase currentPageController: controller.pages[controller.tabIndex]

    property bool isPortrait: PlanckGUI.views.isPortrait

    shown: controller.visible
    onHideRequested: controller.hide()
    onShowRequested: controller.show()

    contentMargin: isPortrait ? 16 : 100
    bottomMargin: 32
    headerMargin: 16
    topMargin: isPortrait ? 16 : 3
    headerComponent: OverlayHeader {
        objectName: "Mixer Menu Header"
        title: (Math.scI18n ? Math.scI18n.t("Настройки микшера") : "Настройки микшера")
        titleHeight: dialog.isPortrait ? 159 : 80
        titleFont: dialog.isPortrait ? Style.fontDisplay : Style.fontH0
        icon: Icons.MixerMenu {
            implicitWidth: dialog.isPortrait ? 33 : 23
            implicitHeight: dialog.isPortrait ? 34 : 24
        }
        gridFlow: dialog.isPortrait ? GridLayout.TopToBottom : GridLayout.LeftToRight
        onCrossClicked: dialog.controller.hide()

        titleComponentSpacing: 16
        titleComponentAttachment: RowLayout {
            spacing: 18
            Loader {
                active: !dialog.isPortrait
                sourceComponent: Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    width: 2
                    height: 48
                    Layout.leftMargin: 18
                    color: Style.base01Color
                }
            }

            TabBar {
                id: tabBar
                objectName: "Mixer Menu TabBar"

                currentIndex: dialog.controller.tabIndex

                Binding {
                    target: controller
                    property: "tabIndex"
                    value: tabBar.currentIndex
                }

                Repeater {
                    model: dialog.controller.pages

                    TabButton {
                        objectName: "Mixer Menu TabButton"
                        width: implicitWidth
                        text: root.scT(modelData.title)
                    }
                }
            }
        }
    }

    contentComponent: Item {
        StackLayout {
            anchors {
                fill: parent
                bottomMargin: dialog.currentPageController.hasAdvancedButton ? 80 : 0
            }
            currentIndex: dialog.controller.tabIndex

            Repeater {
                model: dialog.controller.pages

                Loader {
                    Component.onCompleted: setSource(Qt.resolvedUrl("Pages/MixerMenu" + modelData.type + "Page.qml"), {
                        controller: modelData,
                    })
                }
            }
        }
    }

    // Placing directly inside the dialog to avoid content margins:
    AdvancedButton {
        hasShorterScreen: Config.ui.elevenSixScreenRatio

        objectName: "MixerMenu_AdvancedButton"
        anchors {
            bottom: parent.bottom
            right: parent.right
            bottomMargin: 19
            rightMargin: 16
        }

        visible: dialog.currentPageController.hasAdvancedButton
        onClicked: dialog.currentPageController.onAdvancedButtonClicked()
    }
}
