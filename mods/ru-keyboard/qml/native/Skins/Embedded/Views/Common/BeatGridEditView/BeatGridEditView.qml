import QtQuick 2.15
import QtQuick.Layouts 1.15
import airQuick 1.0
import Planck 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0
import EngineOS.UI.CompositeControls 1.0
import UIKit.Icons 1.0 as Icons
import ".."
import "../../../Items/"
import "../../../Items/Base"
import "../../ControlCenter/Base"
import "Items"
import "Items/Layouts"

Overlay {
    id: beatGridEditView
    objectName: "UniversalBeatGridEditor"

    readonly property BeatGridEditViewControllerInterface viewController: PlanckGUI.views.beatGridEditor(
        planckQuickView.screenLocation
    )
    readonly property PerformanceViewDeckControllerInterface deckController: PlanckGUI.views.performanceViewController
        .deckController
    readonly property int deckIndex: viewController.decksTabBarViewController.currentDeckNumber
    readonly property bool bpmKeyboardVisible: viewController.bpmKeyboardViewController.isOpen

    shown: viewController && viewController.isOpen
    onHideRequested: if (viewController) viewController.close()
    onShowRequested: if (viewController) viewController.open()
    contentMargin: 0
    bottomMargin: 0
    headerMargin: 0
    topMargin: 0
    contentComponent: Rectangle {
        color: Style.surface01Color

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            RowLayout {
                id: topBar

                readonly property real barHeight: 64

                Layout.fillWidth: true
                Layout.maximumHeight: barHeight
                Layout.minimumHeight: barHeight

                spacing: 0

                Icons.BeatGridEditor {
                    objectName: "BeatGridEditor_Icon"
                    color: Style.active01Color
                    height: beatGridEditText.height
                    Layout.preferredWidth: height
                }

                ControlCenterBaseTab {
                    id: beatGridEditText
                    objectName: "BeatGridEditTab"
                    text: (Math.scI18n ? Math.scI18n.t("Редактирование Beat Grid") : "Редактирование Beat Grid")
                    checked: true
                    Layout.maximumHeight: topBar.barHeight
                    Layout.topMargin: -4
                }

                Item {
                    Layout.fillWidth: true
                }

                DialogCloseButton {
                    objectName: "BeatGridEditor_CloseButton"
                    Layout.fillHeight: true
                    Layout.preferredWidth: height
                    onClicked: viewController.close()
                }
            }

            DeckTabs {
                viewController: beatGridEditView.viewController.decksTabBarViewController
                deckController: beatGridEditView.deckController

                Layout.fillWidth: true
                Layout.preferredHeight: 80
                Layout.leftMargin: 8
                Layout.rightMargin: 8
            }

            WaveformOverviewInfo {
                readonly property real marginsH: 8
                readonly property real marginsV: 45

                Layout.fillWidth: true
                Layout.preferredHeight: 86

                Layout.leftMargin: marginsH
                Layout.rightMargin: marginsH
                Layout.topMargin: marginsV
                Layout.bottomMargin: marginsV

                deckIndex: beatGridEditView.deckIndex
            }

            BeatGridEditWaveform {
                Layout.fillWidth: true

                // This isn't ideal but somehow we need to ensure the buttons at the bottom do not overlap the bottom screen border
                Layout.preferredHeight: 242 -
                    (800 -
                        (PlanckGUI.views.isPortrait
                            ? Config.ui.screenResolution.width
                            : Config.ui.screenResolution.height))

                deckIndex: beatGridEditView.visible ? beatGridEditView.deckIndex : 0
            }

            ControlsHint {
                objectName: "BeatGridEditor_PlatterHint"
                readonly property real verticalMargins: 4
                readonly property real horizontalMargins: 8

                Layout.fillWidth: true
                Layout.maximumHeight: 37
                Layout.topMargin: verticalMargins
                Layout.bottomMargin: verticalMargins
                Layout.leftMargin: horizontalMargins
                Layout.rightMargin: horizontalMargins

                isMotorized: Config.device.hasMotorizedPlatters
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                Layout.bottomMargin: 8

                BeatGridEditButtons {
                    width: parent.width
                    height: parent.height
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !bpmKeyboardVisible
                }

                BpmKeyboard {
                    width: parent.width
                    anchors.verticalCenter: parent.verticalCenter
                    visible: bpmKeyboardVisible
                }
            }
        }

        Component.onCompleted: {
            if (!viewController) {
                console.warn(`Component viewController is missing!`)
            }
        }
    }
}
