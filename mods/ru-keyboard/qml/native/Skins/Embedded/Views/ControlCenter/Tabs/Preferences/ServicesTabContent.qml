import QtQuick 2.12
import QtQuick.Layouts 1.12
import "Entries"
import "Entries/Base" as EntryBase
import Planck 1.0
import "Base"

FlickableTabContent {
    content: [LightingServices {}, SyncServices {}, StreamingServices {}, CloudServices {}, SpotifyEnable {},
		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Качество потока") : "Качество потока")
			visible: !root.scOff("gateway")
			readonly property var ids: ["flac", "320k"]
			values: ["Lossless", "320kbps"]
			currentValue: values[Math.max(0, ids.indexOf(root.scQuality))]
			onSelected: function(index) { root.scCall("quality=" + ids[index]) }
		},
		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Загрузка из NetEase") : "Загрузка из NetEase")
			visible: !root.scOff("gateway")
			readonly property var ids: ["official", "deemix"]
			values: ["Official", "Deemix First"]
			currentValue: values[Math.max(0, ids.indexOf(root.scNeteaseMode))]
			onSelected: function(index) { root.scCall("neteaseMode=" + ids[index]) }
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Прямая трансляция") : "Прямая трансляция")
			objectName: "ControlCenter_LiveStream"
			visible: !root.scOff("dsp-guards")
			checkedExternally: !!root.scBroadcastOn
			onClicked: root.scCall("broadcast=" + (root.scBroadcastOn ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Pro DJ Link") : "Pro DJ Link")
			visible: !root.scOff("rb-bridge")
			checkedExternally: !!root.scProlinkShare
			onClicked: root.scCall("prolinkShare=" + (root.scProlinkShare ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Удалённая загрузка (LAN API)") : "Удалённая загрузка (LAN API)")
			checkedExternally: !!root.scRemoteLoad
			onClicked: root.scCall("remoteLoad=" + (root.scRemoteLoad ? 0 : 1))
		}]
}
