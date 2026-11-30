import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import UIKit.Elements as Elements
import UIKit.Style
import Planck 1.0
import EngineOS.UI.Controls 1.0

Popup {
    id: storageModeOverlay

    required property StorageModeInterface view
    readonly property int fadeDuration: 250
    readonly property bool isInitializing: view.initializing

    parent: root
    width: (typeof root !== "undefined" && root && root.transformed ? root.transformed.width : planckQuickView.defaultScreenSize.width)
    height: (typeof root !== "undefined" && root && root.transformed ? root.transformed.height : planckQuickView.defaultScreenSize.height)
    anchors.centerIn: parent
    dim: false
    z: isInitializing ? ZValues.Blocking : ZValues.Modal // if initializing put it above the message boxes
    padding: 0
    visible: view.overlayVisible

    background: Rectangle {
        anchors.fill: parent
        color: Style.surface01Color
    }

    contentItem: Item {
        id: computerModeRect
        objectName: "ComputerMode"
        Column {
            anchors.centerIn: parent
            spacing: PlanckGUI.views.isPortrait ? 64 : 32

            Column {
                visible: !isInitializing
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 24
                Item {
                    width: 194
                    height: 194
                    anchors.horizontalCenter: parent.horizontalCenter
                    Image {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 32 // to visually compensate the vertical offset of the image
                        source: view.exposingDevice ? "img/icon_drive_selected.png" : "img/icon_drive_not_connected.png"
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: `${view.exposingDevice ? "Накопитель подключён" : "Нет подключённого накопителя"}`
                    color: Style.font02Color
                    font: Style.fontH3
                }
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 24
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: (Math.scI18n ? Math.scI18n.t("Память устройства") : "Память устройства")
                    color: Style.font02Color
                    font: Style.mainFont(48)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: view.warningString
                    color: Style.font01Color
                    font: Style.fontH1
                }
            }

            Elements.BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: view.initializationProgress < 1
                visible: isInitializing
            }

            ColoredImage {
                anchors.horizontalCenter: parent.horizontalCenter
                source: view.qrCode
                width: PlanckGUI.views.isPortrait ? 200 : 150
                height: PlanckGUI.views.isPortrait ? 200 : 150
                color: Style.font02Color
                visible: !isInitializing && !view.isDriveValid
            }

            Elements.SecondaryButton {
                objectName: "DeviceStorage_Exit_Mode_Button"
                anchors.horizontalCenter: parent.horizontalCenter
                width: 162
                height: 80
                labelText: view.buttonLabel
                labelFont: Style.fontH2
                backgroundColor: {
                    if (down) {
                        Style.active02Color
                    } else {
                        if (isInitializing) {
                            Style.focus02Color
                        } else {
                            Style.icon02Color
                        }
                    }
                }
                foregroundColor: {
                    if (down) {
                        Style.icon02Color
                    } else {
                        if (isInitializing) {
                            Style.font02Color
                        } else {
                            Style.fontInverted02Color
                        }
                    }
                }
                onClicked: {
                    PlanckGUI.views.storageMode.buttonPressed()
                }
            }
        }

        Text {
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 42
            }
            color: Style.surface03Color
            font: Style.fontH0
            visible: !isInitializing && view.isDriveValid
            text: (Math.scI18n ? Math.scI18n.t("Отформатируйте внутренний накопитель в exFAT") : "Отформатируйте внутренний накопитель в exFAT")
        }
    }
}
