import QtQuick 2.12
import QtQuick.Layouts 1.12
import EngineOS.UI.Style 1.0
import "ControlCenter/Entries"
import "ControlCenter/UberEntries"

Item {
    objectName: "ControlCenter_TabContent"
    Layout.fillWidth: true
    Layout.fillHeight: true

    Flow {
        readonly property int tileWidth: 256
        readonly property real scFit: {
            const room = scUber.y - y - spacing
            for (let f = 1; f > 0.5; f -= 0.01) {
                const rows = Math.ceil(visibleChildren.length / Math.floor(parent.width / f / (tileWidth + spacing)))
                if ((rows * 104 + (rows - 1) * spacing) * f <= room) return f
            }
            return 0.5
        }
        readonly property int numColumns: parent.width / scFit / (tileWidth + spacing)
        scale: scFit
        transformOrigin: Item.Top

        y: 64
        width: numColumns * (tileWidth + spacing) - spacing

        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 24

        Quantize {}
        CCContinue {}
        CCStopTime {}

        BeatGridEdit {}

        SplitCue {}
        CCCrossfaderEnable {}
        CCCrossfaderCurve {}

        SmartScratch {}
        PitchRange {}

        SamplerVolumeLevel {}
        BluetoothVolume {}

        TransitionFxEnable {}

        MixerMenuEnable {}

        AbletonLinkEnable {}
        RecordStatus {}

        ExternalSoftwareFx {}
        ComputerMode {}
		DayModeEnable { }

		Rectangle {
			id: scWaveTile
			objectName: "ControlCenter_WaveformStyle"
			readonly property var ids: ["denon", "rgb", "3band"]
			readonly property string current: ids.indexOf(root.scWave) >= 0 ? root.scWave : "denon"
			width: 256
			height: 104
			radius: 16
			color: Style.surface03Color
			Text {
				x: 14
				y: 8
				text: (Math.scI18n ? Math.scI18n.t("Стиль волновой формы") : "Стиль волновой формы")
				font: Style.fontH4
				color: Style.font01Color
			}
			Row {
				x: 12
				y: 36
				Repeater {
					model: ["DENON", "RGB", "3BAND"]
					Rectangle {
						id: seg
						readonly property string waveId: scWaveTile.ids[index]
						readonly property bool selected: scWaveTile.current === waveId
						objectName: "ControlCenter_WaveformStyle_" + waveId
						width: (scWaveTile.width - 24) / 3
						height: 56
						color: selected ? "#00c3e3" : segTap.pressed ? "#6a6a6a" : "#4a4a4a"
						border {
							width: 1
							color: "#a8a8a8"
						}
						Rectangle {
							id: swatch
							anchors.horizontalCenter: parent.horizontalCenter
							y: 10
							width: 50
							height: 12
							color: "#00c853"
							border {
								width: 1
								color: "#202020"
							}
							gradient: seg.waveId === "rgb" ? rainbow : null
							Gradient {
								id: rainbow
								orientation: Gradient.Horizontal
								GradientStop { position: 0.0; color: "#ff2020" }
								GradientStop { position: 0.2; color: "#ffd000" }
								GradientStop { position: 0.4; color: "#20e040" }
								GradientStop { position: 0.6; color: "#00d8ff" }
								GradientStop { position: 0.8; color: "#3050ff" }
								GradientStop { position: 1.0; color: "#e040ff" }
							}
							Row {
								visible: seg.waveId === "3band"
								x: 1
								y: 1
								Rectangle { width: 14; height: 10; color: "#ffffff" }
								Rectangle { width: 14; height: 10; color: "#ffa500" }
								Rectangle { width: 20; height: 10; color: "#0055e2" }
							}
						}
						Text {
							anchors.horizontalCenter: parent.horizontalCenter
							y: 28
							text: modelData
							font: Style.fontH5
							color: "#ffffff"
						}
						MouseArea {
							id: segTap
							anchors.fill: parent
							onClicked: if (!seg.selected) { root.scWave = seg.waveId; root.scCall("waveform=" + seg.waveId) }
						}
					}
				}
			}
		}

			Rectangle {
				id: scUpfaderEchoTile
				objectName: "ControlCenter_UpfaderEcho"
				visible: root.scHasMixer && !root.scHasStockTransitionTile && !root.scHasHardwareFaderFxButtons
				width: 256
				height: 104
				radius: 16
				color: Style.surface03Color
				Text {
					x: 14
					y: 8
					text: (Math.scI18n ? Math.scI18n.t("Fader Echo") : "Fader Echo")
					font: Style.fontH4
					color: Style.font01Color
				}
				Row {
					x: 12
					y: 36
					Repeater {
						model: ["Off", "All", "Upfader"]
						Rectangle {
							readonly property var vfx: PlanckGUI.views.transitionFx
							readonly property bool selected: vfx ? (index === 0 ? !vfx.enabled : (vfx.enabled && (index === 2 ? vfx.triggerSource === 1 : vfx.triggerSource !== 1))) : (index === 0 ? !root.scUpfaderEcho : (index === 2 && root.scUpfaderEcho))
							width: (scUpfaderEchoTile.width - 24) / 3
							height: 56
							color: selected ? "#00c3e3" : upfaderEchoTap.pressed ? "#6a6a6a" : "#4a4a4a"
							border {
								width: 1
								color: "#a8a8a8"
							}
							Text {
								anchors.centerIn: parent
								text: root.scT(modelData).toUpperCase()
								font: Style.fontH5
								color: "#ffffff"
							}
							MouseArea {
								id: upfaderEchoTap
								anchors.fill: parent
								onClicked: {
									const vfx = PlanckGUI.views.transitionFx
									const on = index !== 0
									root.scUpfaderEcho = on
									root.scSetTransitionFx(vfx, on, index === 2)
									root.scCall("upfaderEcho=" + (on ? "1" : "0"))
								}
							}
						}
					}
				}
			}

		Rectangle {
			id: scSyncTile
			objectName: "ControlCenter_SmartSync"
			readonly property var translator: Planck.getProperty("/Client/Preferences/Profile/Application/SyncMode").translator
			width: 256
			height: 104
			radius: 16
			color: Style.surface03Color
			Text {
				x: 14
				y: 8
				text: root.scT((Math.scI18n ? Math.scI18n.t("Smart Sync") : "Smart Sync"))
				font: Style.fontH4
				color: Style.font01Color
			}
			Row {
				x: 12
				y: 36
				Repeater {
					model: scSyncTile.translator.entries
					Rectangle {
						objectName: "ControlCenter_SmartSync_" + modelData
						width: (scSyncTile.width - 24) / 3
						height: 56
						color: scSyncTile.translator.index === index ? "#00c3e3" : syncTap.pressed ? "#6a6a6a" : "#4a4a4a"
						border {
							width: 1
							color: "#a8a8a8"
						}
						Text {
							anchors.centerIn: parent
							text: modelData.toUpperCase()
							font: Style.fontH5
							color: "#ffffff"
						}
						MouseArea {
							id: syncTap
							anchors.fill: parent
							onClicked: {
								scSyncTile.translator.index = index
								root.scWidenAll() // show the effect at once
							}
						}
					}
				}
			}
		}
    }

	UberEntries {
		id: scUber
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 32
        }
    }
}
