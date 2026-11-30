import QtQuick 2.12
import QtQuick.Layouts 1.12
import QtQml.Models 2.12

import EngineOS.UI.Controls 1.0

import Planck 1.0
import "Preferences"
import "Preferences/Entries"
import "Preferences/Entries/Base"
import "Preferences/Entries/Base" as EntryBase
import "Preferences/Base"

ColumnLayout {
    id: layourManagerTab

    readonly property ControlCenterInterface controlCenter: PlanckGUI.views.controlCenter

    Item {
        Layout.preferredHeight: 32
    }

    LayoutViewTab {
        Layout.maximumHeight: 80
        Layout.leftMargin: layourManagerTab.controlCenter.narrow ? 24 : 88
        Layout.rightMargin: layourManagerTab.controlCenter.narrow ? 24 : 88
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.leftMargin: layourManagerTab.controlCenter.narrow ? 24 : 88
        Layout.rightMargin: layourManagerTab.controlCenter.narrow ? 24 : 88

        FlickableTabContent {
            id: flickable
            anchors.fill: parent
            content: [
                PrefsHeadline {
                    text: (Math.scI18n ? Math.scI18n.t("РАСКЛАДКА ИСПОЛНЕНИЯ") : "РАСКЛАДКА ИСПОЛНЕНИЯ")
                },
                DeckStyle {},
                DeckLayout {},
                DeckCount {},
                WaveformCount {},
                WaveformOrientation {},
                PadsViewEnable {},
                PerformanceLibraryEnable {},
                DisplayAlbumArt {},
                DJFxEnable {},
                PrefsHeadline {
                    text: (Math.scI18n ? Math.scI18n.t("ПОВЕДЕНИЕ ДЕКИ") : "ПОВЕДЕНИЕ ДЕКИ")
                    visible: deckSwap.visible || showLayerB.visible
                },
                ShowLayerB {
                    id: showLayerB
                },
                DeckSwap { id: deckSwap },
		PrefsHeadline {
			text: (Math.scI18n ? Math.scI18n.t("ПРЕСЕТ ВИДА ENGINEX") : "ПРЕСЕТ ВИДА ENGINEX")
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Обратный отсчёт Cue") : "Обратный отсчёт Cue")
			checkedExternally: !!root.scCueCountdown
			onClicked: root.scCall("cueCountdown=" + (root.scCueCountdown ? 0 : 1))
		},

		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Масштаб интерфейса") : "Масштаб интерфейса")
			entryWidth: narrow ? 104 : 88
			readonly property var ids: ["110", "105", "100", "95", "90", "85", "80", "75"]
			values: ["110%", "105%", "100%", "95%", "90%", "85%", "80%", "75%"]
			currentValue: values[Math.max(0, ids.indexOf(String(root.scUIScale)))]
			onSelected: function(index) { if (ids[index] !== String(root.scUIScale)) root.scCall("uiScale=" + ids[index]) }
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Двухколоночный просмотр") : "Двухколоночный просмотр")
			checkedExternally: !!root.scDualColumn
			onClicked: root.scCall("browserDualColumn=" + (root.scDualColumn ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Банк пэдов Beat Jump") : "Банк пэдов Beat Jump")
			visible: root.scIsMixstream
			checkedExternally: !!root.scBeatJumpPads
			onClicked: root.scCall("beatJumpPads=" + (root.scBeatJumpPads ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Pitch Bend → Beat Jump") : "Pitch Bend → Beat Jump")
			visible: root.scIsMixstream
			checkedExternally: !!root.scPitchBendBeatJump
			onClicked: root.scCall("pitchBendBeatJump=" + (root.scPitchBendBeatJump ? 0 : 1))
		},
			EntryBase.ListEntry {
				visible: root.scIsMixstream
				text: (Math.scI18n ? Math.scI18n.t("Слот FX 1") : "Слот FX 1")
				values: ["Echo", "Flanger", "Delay", "Phaser"]
				currentValue: (root.scMixstreamFx && root.scMixstreamFx[0]) || "Echo"
				onSelected: function(index) { root.scCall("mixstreamFx1=" + values[index]) }
			},
			EntryBase.ListEntry {
				visible: root.scIsMixstream
				text: (Math.scI18n ? Math.scI18n.t("Слот FX 2") : "Слот FX 2")
				values: ["Echo", "Flanger", "Delay", "Phaser"]
				currentValue: (root.scMixstreamFx && root.scMixstreamFx[1]) || "Flanger"
				onSelected: function(index) { root.scCall("mixstreamFx2=" + values[index]) }
			},
			EntryBase.ListEntry {
				visible: root.scIsMixstream
				text: (Math.scI18n ? Math.scI18n.t("Слот FX 3") : "Слот FX 3")
				values: ["Echo", "Flanger", "Delay", "Phaser"]
				currentValue: (root.scMixstreamFx && root.scMixstreamFx[2]) || "Delay"
				onSelected: function(index) { root.scCall("mixstreamFx3=" + values[index]) }
			},
			EntryBase.ListEntry {
				visible: root.scIsMixstream
				text: (Math.scI18n ? Math.scI18n.t("Слот FX 4") : "Слот FX 4")
				values: ["Echo", "Flanger", "Delay", "Phaser"]
				currentValue: (root.scMixstreamFx && root.scMixstreamFx[3]) || "Phaser"
				onSelected: function(index) { root.scCall("mixstreamFx4=" + values[index]) }
			},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Поменять местами Loop и Beat Jump") : "Поменять местами Loop и Beat Jump")
			visible: root.scHasAutoLoopKnob
			checkedExternally: !!root.scSwapLoopOrder
			onClicked: root.scCall("swapLoopOrder=" + (root.scSwapLoopOrder ? 0 : 1))
		},

		EntryBase.ListEntry { // #201 Linked View: one selector, so Stock (the player's own layouts) is always one step back
			id: scLinkedViewEntry
			text: (Math.scI18n ? Math.scI18n.t("Связанный вид") : "Связанный вид")
			entryWidth: 176 // "Paired Player" does not fit the stock 136
			visible: root.scIsPlayerBoard
			readonly property int at: !root.scFourDeckOn ? 0 : root.scIsPlayerBoard && root.scPairedSetting ? 1 : values.length - 1
			values: root.scIsPlayerBoard ? ["Stock", "Paired Player", "4 Decks"] : ["Stock", "4 Decks"]
			currentValue: values[at]
			// Stock <-> the 4-deck layout is an Engine restart; Paired Player <-> 4 Decks (both in that layout) is not.
			onSelected: function(index) {
				if (index === at) return
				var paired = root.scIsPlayerBoard && index === 1
				if (index === 0) root.scRestartCall("fourDeckWaveform=0")
				else if (!root.scFourDeckOn) root.scRestartCall(paired ? "pairedView=1" : "fourDeckWaveform=1")
				else root.scCall("pairedView=" + (paired ? 1 : 0))
			}
		},
		PrefsHeadline { // Stock on a player: its single / dual layer views are stock's own switches
			visible: root.scIsPlayerBoard && scLinkedViewEntry.at === 0
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			Layout.preferredHeight: implicitHeight
			color: "#9a9a9a"
			text: (Math.scI18n ? Math.scI18n.t("Один или два слоя: Shift + Layer либо Layout > PERFORMANCE LAYOUT > Deck Layout") : "Один или два слоя: Shift + Layer либо Layout > PERFORMANCE LAYOUT > Deck Layout")
		},
		PrefsHeadline {
			visible: root.scIsPlayerBoard && root.scPairedSetting
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			Layout.preferredHeight: implicitHeight
			color: "#9a9a9a"
			// translate() leaves lines with comparisons alone: pick by index.
			text: [(Math.scI18n ? Math.scI18n.t("Связанные плееры: активный слой первого и активная дека второго отображаются отдельными дорожками.") : "Связанные плееры: активный слой первого и активная дека второго отображаются отдельными дорожками."), (Math.scI18n ? Math.scI18n.t("Для связанных плееров выберите 4-Deck Role: Auto, 1+3, 2+4, 1 или 2") : "Для связанных плееров выберите 4-Deck Role: Auto, 1+3, 2+4, 1 или 2")][root.scPairedOn || !root.scFourDeckRole ? 0 : 1]
		},
		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Режим 4 дек") : "Режим 4 дек")
			entryWidth: 104
			visible: root.scIsPlayerBoard && root.scFourDeckOn
			readonly property var ids: ["auto", "13", "24", "12", "34", "1", "2"]
			values: ["Auto", "1+3", "2+4", "1+2", "3+4", "1", "2"]
			currentValue: values[Math.max(0, ids.indexOf(root.scFourDeckRoleSetting))]
			onSelected: function(index) { if (ids[index] !== root.scFourDeckRoleSetting) root.scRestartCall("fourDeckRole=" + ids[index]) }
		},
		EntryBase.ListEntry {
			id: scShadowModeEntry
			readonly property var ids: ["auto", "engine", "cdj"]
			readonly property int at: Math.max(0, ids.indexOf(root.scShadowMode))
			text: (Math.scI18n ? Math.scI18n.t("Режим Shadow Deck") : "Режим Shadow Deck")
			visible: root.scIsPlayerBoard && root.scFourDeckOn
			entryWidth: 176 // "All Engine Mode" does not fit the stock 136
			values: ["Auto", "All Engine Mode", "All CDJ Mode"]
			currentValue: values[at]
			// Live (#201): stream-sync reads the mode per request and the QML follows each slot's path.
			onSelected: function(index) { if (index !== at) root.scCall("shadowMode=" + ids[index]) }
		},
		PrefsHeadline { // one sentence on the selected mode; too long for the row itself
			visible: root.scIsPlayerBoard && root.scFourDeckOn
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			Layout.preferredHeight: implicitHeight
			color: "#9a9a9a"
			text: [(Math.scI18n ? Math.scI18n.t("Auto: доступные для копирования треки загружаются локально; для остальных треков с CDJ показывается его волновая форма") : "Auto: доступные для копирования треки загружаются локально; для остальных треков с CDJ показывается его волновая форма"), (Math.scI18n ? Math.scI18n.t("All Engine Mode: Engine загружает все источники и отображает их как локальные деки") : "All Engine Mode: Engine загружает все источники и отображает их как локальные деки"), (Math.scI18n ? Math.scI18n.t("All CDJ Mode: треки не загружаются; отображается режим CDJ / Pro DJ Link") : "All CDJ Mode: треки не загружаются; отображается режим CDJ / Pro DJ Link")][scShadowModeEntry.at]
		}
            ]
        }
    }
}
