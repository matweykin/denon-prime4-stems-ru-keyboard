import QtQuick 2.0
import StateMap 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0

import Embedded

Rectangle {
    id: thisLayer
    width: 1216
    height: 112
    color: Style.surface01Color

    property int deckLayerIndex
    property string deckLayer
    property string mixerUuid

    property color deckLabelColor: Style.fontInverted02Color

    readonly property QObjProperty pNetworkId: Planck.getProperty("/Network/NetworkId")
    readonly property string networkId: pNetworkId.translator ? pNetworkId.translator.string : ""

    property int currentAssignedChannel: -1

    Rectangle {
        id: deckLabel
        x: 24
        width: 64
        height: 64
        anchors.verticalCenter: parent.verticalCenter
        color: "transparent"
        border.width: 3
        border.color: thisLayer.deckLabelColor
        radius: 5
        antialiasing: true
        visible: true

        Text {
            anchors {
                centerIn: parent
                verticalCenterOffset: 1
            }

            text: deckLayer
            color: parent.border.color
            font: deckLabelFont.font

            AIRFont {
                id: deckLabelFont
                pointSizeF: 35
                family: root.robotoRegularFontLoader.name
            }
        }
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 144

        Row {
            height: parent.height
            spacing: 2

            Repeater {
                id: channelRepeater
                model: Planck.engineConnect.numberOfMixerChannels

                SingleEntry {
                    width: Math.min(200, 800 / channelRepeater.count)
                    text: index + 1
                    selected: thisLayer.currentAssignedChannel == index

                    onClicked: {
                        pMixerChannelAssignment.translator.string =
                            Planck.engineConnect.generateChannelAssignmentString(
                                thisLayer.networkId,
                                thisLayer.deckLayerIndex + 1
                            )
                    }

                    showGray: isOtherHostAssignedToThisChannel && isLayerAssignedToThisChannel

                    readonly property QObjProperty pMixerChannelAssignment: Planck.getProperty(
                        "/RemoteState/%1/RemoteProperties/Mixer/ChannelAssignment%2".arg(mixerUuid).arg(index + 1)
                    )
                    readonly property string mixerChannelAssignmentState: pMixerChannelAssignment.translator
                        ? pMixerChannelAssignment.translator.string
                        : ""
                    property bool isHostAssignedToThisChannel: false
                    property bool isLayerAssignedToThisChannel: false
                    property bool isOtherHostAssignedToThisChannel: false

                    onMixerChannelAssignmentStateChanged: {
                        var reset = false

                        if (mixerChannelAssignmentState.length == 0 || !thisLayer.enabled) {
                            reset = true
                        } else {
                            try {
                                var jState = JSON.parse(mixerChannelAssignmentState)
                                var assignment = jState["string"]

                                if (assignment.length === 0 || assignment === ",1") {
                                    reset = true
                                } else {
                                    var parts = assignment.split(",")

                                    if (parts.length === 2) {
                                        isHostAssignedToThisChannel = parts[0] == thisLayer.networkId

                                        isLayerAssignedToThisChannel =
                                            parts[1] == "%1".arg(thisLayer.deckLayerIndex + 1)

                                        isOtherHostAssignedToThisChannel =
                                            !isHostAssignedToThisChannel && isLayerAssignedToThisChannel

                                        if (isHostAssignedToThisChannel && isLayerAssignedToThisChannel) {
                                            thisLayer.currentAssignedChannel = index
                                        } else if (thisLayer.currentAssignedChannel == index) {
                                            thisLayer.currentAssignedChannel = -1
                                        }
                                    } else {
                                        reset = true
                                    }
                                }
                            } catch (err) {
                                reset = true
                                console.log("[MixerChannelAssignment] Couldn't parse:", mixerChannelAssignmentState)
                            }
                        }

                        if (reset) {
                            isHostAssignedToThisChannel = false
                            isLayerAssignedToThisChannel = false
                            isOtherHostAssignedToThisChannel = false

                            if (thisLayer.currentAssignedChannel == index) thisLayer.currentAssignedChannel = -1
                        }
                    }
                }
            }
        }

        SingleEntry {
            id: noneEntry
            anchors.right: parent.right
            anchors.rightMargin: 17
            text: (Math.scI18n ? Math.scI18n.t("Нет") : "Нет")
            selected: currentAssignedChannel == -1
            backgroundColor: Style.surface03Color

            function resetAssignedChannel() {
                for (var i = 0; i < channelRepeater.model; i++) {
                    var entry = channelRepeater.itemAt(i)

                    if (entry.selected) {
                        entry.pMixerChannelAssignment.translator.string =
                            Planck.engineConnect.generateChannelAssignmentString("", "")
                    }
                }
            }

            onClicked: resetAssignedChannel()
        }

        onEnabledChanged: {
            if (!thisLayer.enabled && thisLayer.currentAssignedChannel !== -1) {
                noneEntry.resetAssignedChannel()
            }
        }
    }
}
