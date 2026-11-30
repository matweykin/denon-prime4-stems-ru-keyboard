import QtQuick 2.12
import QtQuick.Layouts 1.12
import "Entries"
import "Entries/Base" as EntryBase
import Planck 1.0
import "Base"

FlickableTabContent {
    content: [
        MotorizedPlatterStart {},
        MotorizedPlatterTorque {},
        TrackSpeed {},
        TurntableMode {},
        TrackStartPosition {},
        MaintainPlayState {},
        CensorBehavior {},
        StemFxBehavior {},
        DefaultSpeedRange {},
        NudgeSensitivity {},
        SyncMode {},
        SyncButtonAction {},
        PitchControlType {},
        PitchBendBehavior {},
        KeySyncMode {},
		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Восстановление BPM при выключении Sync") : "Восстановление BPM при выключении Sync")
			checkedExternally: !!root.scRestoreBpmOnUnsync
			onClicked: root.scCall("restoreBpmOnUnsync=" + (root.scRestoreBpmOnUnsync ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Мягкий лимитер Master") : "Мягкий лимитер Master")
			visible: !root.scOff("dsp-guards")
			checkedExternally: !!root.scMasterLimiter
			onClicked: root.scCall("masterLimiter=" + (root.scMasterLimiter ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Auto-Gain") : "Auto-Gain")
			visible: !root.scOff("dsp-guards")
			checkedExternally: !!root.scAutoGain
			onClicked: root.scCall("autoGain=" + (root.scAutoGain ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Выход Hi-Fi") : "Выход Hi-Fi")
			visible: root.scIsPlayerBoard && !root.scOff("dsp-guards") && !root.scOff("hifi-output")
			checkedExternally: !!root.scHifiOutput
			onClicked: root.scCall("hifiOutput=" + (root.scHifiOutput ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Fader Echo") : "Fader Echo")
			visible: root.scHasMixer && !root.scHasStockTransitionTile && !root.scHasHardwareFaderFxButtons && !root.scOff("dsp-guards")
			checkedExternally: !!root.scUpfaderEcho
			onClicked: root.scCall("upfaderEcho=" + (root.scUpfaderEcho ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Режим эквалайзера Stems") : "Режим эквалайзера Stems")
			visible: root.scHasStemsEq && !root.scOff("stems-eq")
			checkedExternally: !!root.scStemsEqMode
			onClicked: root.scCall("stemsEqMode=" + (root.scStemsEqMode ? 0 : 1))
		},

		EntryBase.PrefsConditionalEntry {
			active: root.scIsMixstream && root.scHasStemsEq
			sourceComponent: EntryBase.ListEntry {
				objectName: "EngineX_StemsEqDecks"
				text: (Math.scI18n ? Math.scI18n.t("Эквалайзер Stems") : "Эквалайзер Stems")
				values: ["Deck 1", "Deck 2"]
				readonly property var modes: [1, 2].map(ch => Planck.getProperty("/Engine/Mixer/Channel" + ch + "/ChannelStrip/Mode").translator)
				currentValue: values.filter((name, i) => modes[i].index === 1)
				onSelected: function(index) { modes[index].index = modes[index].index === 1 ? 0 : 1 }
			}
		},

		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Стиль Color FX") : "Стиль Color FX")
			// Played by each channel's filter knob; shown only where the hook installed that (its ready marker).
			visible: root.scColorFxAvailable && !root.scOff("dsp-guards")
			readonly property var ids: ["off", "spiral", "pitch_echo", "slip_roll", "dub_echo", "space"]
			values: ["Off", "Spiral", "Pitch Echo", "Slip Roll", "Dub Echo", "Space"]
			currentValue: values[Math.max(0, ids.indexOf(root.scPioneerFx))]
			onSelected: function(index) { root.scCall("pioneerFx=" + ids[index]) }
		},
		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Режим времени задержки PX") : "Режим времени задержки PX")
			visible: root.scHasPxDelay && !root.scOff("dsp-guards")
			entryWidth: 232 // two long labels in every language ("Predeterminado (desactivado)"): the 136 px default made them run into each other
			values: ["Default (Off)", "Milliseconds (ms)"]
			currentValue: values[root.scFxTimeMode === "ms" ? 1 : 0]
			onSelected: function(index) { root.scCall("fxTimeMode=" + (index === 1 ? "ms" : "beats")) }
		},
		Text {
			visible: root.scHasPxDelay && !root.scOff("dsp-guards")
			Layout.fillWidth: true
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			color: "#9a9a9a"
			font.pixelSize: 16
			text: (Math.scI18n ? Math.scI18n.t("Только для Spiral / Pitch Echo / Dub Echo; штатные Beat FX остаются в долях") : "Только для Spiral / Pitch Echo / Dub Echo; штатные Beat FX остаются в долях")
		},
		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Время задержки PX (мс)") : "Время задержки PX (мс)")
			visible: root.scHasPxDelay && root.scFxTimeMode === "ms" && !root.scOff("dsp-guards")
			readonly property var times: [10, 18, 33, 60, 110, 200, 364, 500, 663, 1207, 2197, 4000]
			values: times.map(n => String(n))
			currentValue: String(root.scFxTimeMs)
			onSelected: function(index) { root.scCall("fxTimeMs=" + times[index]) }
		}
    ]
}
