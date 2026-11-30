import QtQuick 2.0
import Planck 1.0
import EngineOS.UI.Style 1.0
import "../../../Items"

MouseArea {
    id: entry

    width: !!parent ? parent.width : 0
    height: 112
    property int delegateIndex: index

    readonly property var listView: ListView.view

    readonly property bool isRecordingDevice: path === listView.recordingDevice
    readonly property bool isNetworkDrive: type === HotPlugger.NETWORK

    property bool isSource: path === listView.currentDevice
    property bool isStorage: false

    property color foregroundColor: Style.surface01Color
    Behavior on foregroundColor {
        ColorAnimation {
            duration: 205
        }
    }

    property alias backgroundColor: entryBackground.color
    property alias spinnerVisible: spinner.visible
    property bool showPlayerNumber: false
    property color mediaSourceColor: Style.active01Color
    property string mediaSourceText: "SOURCE"
    property string mediaStorageText: "STORAGE"

    // Array of Components used in Loaders on the right side of the entry.
    property var accessories: [entry.mediaSource, entry.playerNumber]

    readonly property Component mediaSource: Rectangle {
        objectName: "SourceSelect_ListDelegate_MediaSource"
        anchors.verticalCenter: parent.verticalCenter

        width: mediaSourceText.width + 40
        height: 50

        border {
            width: 2
            color: entry.mediaSourceColor
        }

        visible: entry.isSource
        color: Style.surface01Color

        Text {
            id: mediaSourceText
            anchors.centerIn: parent

            text: entry.mediaSourceText
            font: listView.entryCurrentDeviceFont.font
            color: entry.mediaSourceColor
        }
    }

    readonly property Component mediaStorage: Rectangle {
        anchors.verticalCenter: parent.verticalCenter

        width: mediaStorageText.width + 40
        height: 50

        border {
            width: 2
            color: entry.mediaSourceColor
        }

        visible: entry.isStorage
        color: Style.surface01Color

        Text {
            id: mediaStorageText
            anchors.centerIn: parent

            text: entry.mediaStorageText
            font: listView.entryCurrentDeviceFont.font
            color: entry.mediaSourceColor
        }
    }

    readonly property Component playerNumber: Column {
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 5
        visible: identifier.length === 1 && entry.showPlayerNumber

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            elide: Text.ElideMiddle

            text: (Math.scI18n ? Math.scI18n.t("ПЛЕЕР") : "ПЛЕЕР")
            font: listView.entryFontSmall.font
            color: entry.foregroundColor
        }

        Text {
            objectName: "SourceSelect_ListDelegate_PlayerNumber"
            anchors.horizontalCenter: parent.horizontalCenter
            elide: Text.ElideMiddle

            text: identifier
            font: listView.entryFontBig.font
            color: entry.foregroundColor
        }
    }

    readonly property Component recordingDestination: Row {
        anchors.verticalCenter: parent.verticalCenter
        height: 50
        spacing: 10

        visible: entry.isRecordingDevice

        ColoredImage {
            anchors.verticalCenter: parent.verticalCenter
            source: Qt.resolvedUrl("../../img/icon_rec.png")
            color: entry.foregroundColor

            Rectangle {
                anchors.centerIn: parent
                width: 22
                height: width
                radius: width / 2
                color: Style.systemRed01Color
                visible: listView.recordingActive
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "ЗАПИСЬ"
            font: listView.entryCurrentDeviceFont.font
            color: entry.foregroundColor
        }
    }

    readonly property Component mediaEjectable: MediaEject {
        objectName: "SourceSelect_ListDelegate_EjectButton"
        anchors.verticalCenter: parent.verticalCenter
        visible: isEjectable && !isMigrating
        pathToEject: path
    }

    Rectangle {
        id: entryBackground
        objectName: "DeviceListEntry_EntryBackground"
        anchors.fill: parent
        color: Style.surface01Color
        property alias colorAnimationRunning: colorAnimation.running
        Behavior on color {
            ColorAnimation {
                id: colorAnimation
                duration: 205
            }
        }

        ColoredImage {
            id: icon
            objectName: "SourceSelect_ListDelegate_SourceIcon"
            x: 33
            visible: !spinner.visible
            anchors.verticalCenter: parent.verticalCenter
            source: {
                const iconsPath = "qrc:/Skins/UIKit/Icons/"
                if (root.isRadxa) {
                    if (isDemoDevice) {
                        iconsPath + "SourceDemo.png"
                    } else if (isSamplerDemoDevice) {
                        iconsPath + "SourceSampler.png"
                    } else if (isEaasService) {
                        iconsPath + "SourceEngineRemoteLibrary.png"
                    } else if (isOfflineLibraryDevice) {
                        iconsPath + "Import.png"
                    } else if (type === HotPlugger.USB) {
                        iconsPath + "SourceUSB.png"
                    } else if (type === HotPlugger.FOLDER) {
                        if (cloudServiceName !== "") {
                            iconsPath + "Source%1.png".arg(cloudServiceName)
                        } else {
                            iconsPath + "SourceUSB.png"
                        }
                    } else if (type === HotPlugger.SD) {
                        iconsPath + "SourceSDCard.png"
                    } else if (type === HotPlugger.NETWORK) {
                        iconsPath + "SourceNetwork.png"
                    } else if (type === HotPlugger.SATA) {
                        iconsPath + "SourceInternalHDD.png"
                    } else {
                        ;("")
                    }
                } else {
                    if (type === HotPlugger.NETWORK) {
                        iconsPath + "SourceNetwork.png"
                    } else if (type === HotPlugger.SD && Qt.platform.os === "osx") {
                        iconsPath + "SourceSDCard.png"
                    } else if (isEaasService) {
                        iconsPath + "SourceEngineRemoteLibrary.png"
                    } else if (type === HotPlugger.FOLDER) {
                        if (cloudServiceName !== "") {
                            iconsPath + "Source%1.png".arg(cloudServiceName)
                        } else {
                            iconsPath + "SourceUSB.png"
                        }
                    } else {
                        iconsPath + "SourceUSB.png"
                    }
                }
            }

            color: entry.foregroundColor
        }

        Spinner {
            id: spinner
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            visible: false

            spinnerColor: entry.foregroundColor
            running: visible
        }

        Text {
            objectName: "SourceSelect_ListDelegate_ReadOnlyText"
            anchors {
                horizontalCenter: icon.horizontalCenter
                top: icon.bottom
            }

            text: (Math.scI18n ? Math.scI18n.t("Только чтение") : "Только чтение")
            font: listView.deviceReadOnlyFont.font
            color: entry.foregroundColor
            visible: readOnly !== undefined && readOnly && !spinner.visible
        }

        Text {
            id: deviceName
            objectName: "SourceSelect_ListDelegate_Title"
            anchors {
                left: icon.right
                right: accessories.left
                margins: 35
                verticalCenter: parent.verticalCenter
            }
            elide: Text.ElideMiddle

            text: shortName
            font: listView.entryFont.font
            color: entry.foregroundColor
        }

        Text {
            anchors {
                left: deviceName.left
                top: deviceName.bottom
            }
            visible: identifier.length > 1

            text: identifier
            font: listView.entryFontSmall.font
            color: entry.foregroundColor
        }

        Row {
            id: accessoriesRow
            spacing: 40
            anchors {
                right: parent.right
                top: parent.top
                bottom: parent.bottom
                rightMargin: 30
            }

            Repeater {
                model: entry.accessories
                Loader {
                    sourceComponent: modelData
                    onItemChanged: item.parent = accessoriesRow
                }
            }
        }
    }
}
