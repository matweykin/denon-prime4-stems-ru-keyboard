import QtQuick 2.12
import QtQuick.Layouts 1.12
import "Entries"
import "Entries/Base" as EntryBase
import Planck 1.0
import "Base"

FlickableTabContent {
    content: [

		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Язык") : "Язык")
			readonly property var ids: ["en", "zh-Hans", "zh-Hant", "es"]
			values: ["English", "简体中文", "繁體中文", "Español"]
			currentValue: values[Math.max(0, ids.indexOf(root.scLang))]
			onSelected: function(index) {
				if (ids[index] !== root.scLang) root.scCall("lang=" + ids[index])
			}
		},

		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Яркость подсветки пэдов") : "Яркость подсветки пэдов")
			readonly property var ids: [100, 80, 60, 40, 20]
			values: ["100%", "80%", "60%", "40%", "20%"]
			currentValue: values[Math.max(0, ids.indexOf(root.scLedBrightness))]
			onSelected: function(index) { root.scCall("ledBrightness=" + ids[index]) }
		},

		EntryBase.PrefsButtonEntry {
			text: (Math.scI18n ? Math.scI18n.t("Питание") : "Питание")
			buttonText: (Math.scI18n ? Math.scI18n.t("Выключить") : "Выключить")
			onClicked: Planck.quit(QuitReasons.Poweroff, false)
		},

        EntryBase.ListEntry {
            text: (Math.scI18n ? Math.scI18n.t("Скопировать настройки с другой деки") : "Скопировать настройки с другой деки")
            objectName: "EngineX_CopySettings"
            values: ["Select a deck"].concat(root.scCopyState.peers || [])
            currentValue: values[0]
            onSelected: function(index) { if (index > 0) root.scCopyBegin(values[index]) }
        },
        EntryBase.PrefsButtonEntry {
            text: (Math.scI18n ? Math.scI18n.t("Отменить последнее копирование") : "Отменить последнее копирование")
            objectName: "EngineX_UndoSettings"
            buttonText: "Отменить"
            enabled: !!root.scCopyState.undo || !!root.scCopyState.rollback
            onClicked: root.scCopyUndo()
        },

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Высокоскоростная карта SD") : "Высокоскоростная карта SD")
			objectName: "EngineX_SdHighSpeed"
			visible: !root.scIsAZ04
			checkedExternally: !!root.scSdHighSpeed
			onClicked: root.scCall("sdHighSpeed=" + (root.scSdHighSpeed ? 0 : 1))
		},
		Text {
			objectName: "EngineX_SdHighSpeedHint"
			visible: !root.scIsAZ04
			Layout.fillWidth: true
			Layout.preferredHeight: implicitHeight
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			color: "#9a9a9a"
			font.pixelSize: 16
			text: (Math.scI18n ? Math.scI18n.t("Экспериментально ускоряет чтение SD примерно вдвое. Выключите, если карта не распознаётся.") : "Экспериментально ускоряет чтение SD примерно вдвое. Выключите, если карта не распознаётся.")
		},
		Text {
			objectName: "EngineX_SdHighSpeedPending"
			visible: !root.scIsAZ04 && root.scSdHighSpeedPending
			Layout.fillWidth: true
			Layout.preferredHeight: implicitHeight
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			color: "#ffb74d"
			font.pixelSize: 16
			text: (Math.scI18n ? Math.scI18n.t("Применится при следующем запуске или подключении SD-карты") : "Применится при следующем запуске или подключении SD-карты")
		},

		EntryBase.SwitchEntry {
			id: scRemoteAccessRow
			objectName: "EngineX_RemoteAccess"
			text: (Math.scI18n ? Math.scI18n.t("Удалённый доступ") : "Удалённый доступ")
			checkedExternally: !!root.scRemoteAccess
			onClicked: root.scTunnelToggle(!root.scRemoteAccess)
		},
		Text {
			objectName: "EngineX_RemoteAccessStatus"
			Layout.fillWidth: true
			Layout.preferredHeight: implicitHeight
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			color: root.scRemoteAccessStatus === "error" ? "#ff6b6b" : "#9a9a9a"
			font.pixelSize: 16
			text: root.scRemoteAccessLine()
			textFormat: Text.PlainText
		},
		Text {
			objectName: "EngineX_RemoteAccessHint"
			Layout.fillWidth: true
			Layout.preferredHeight: implicitHeight
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			color: "#9a9a9a"
			font.pixelSize: 16
			text: (Math.scI18n ? Math.scI18n.t("QR-код внизу раздела «О системе / Обновление» откроет панель.") : "QR-код внизу раздела «О системе / Обновление» откроет панель.")
		},
		PlayerNumber { },
        WiFi {},
        Bluetooth {},
        StemsDownload {},
        Time {},
        ClockFormat {},
        TimeZone {},
        TimeZoneAutoset {},
        HotCueCountdown {},
        ScratchMode {},
        PlatterCalibration {},

		EntryBase.ListEntry {
			objectName: "EngineX_JogInvertLeft"
			text: root.scIsPlayerBoard ? (Math.scI18n ? Math.scI18n.t("Реверс джога") : "Реверс джога") : (Math.scI18n ? Math.scI18n.t("Реверс левого джога") : "Реверс левого джога")
			visible: root.scHasJogWheel
			values: ["Off", "On"]
			currentValue: values[root.scReverseJogLeft ? 1 : 0]
			onSelected: function(index) { root.scCall("jogInvertLeft=" + index) }
		},
		EntryBase.ListEntry {
			objectName: "EngineX_JogInvertRight"
			text: (Math.scI18n ? Math.scI18n.t("Реверс правого джога") : "Реверс правого джога")
			visible: root.scHasJogWheel && !root.scIsPlayerBoard
			values: ["Off", "On"]
			currentValue: values[root.scReverseJogRight ? 1 : 0]
			onSelected: function(index) { root.scCall("jogInvertRight=" + index) }
		},
        PlayheadPosition {},
        HideTitleArtist {},
        TrackPreview {},
        PreviewVolume {},
        ScreensaverEntry {},
        ScreenBrightness {},
        ScreenBrightnessOnBattery {},
        BrowseEncoderBehavior {},
        MPCeLEDBloom {}
    ]
}
