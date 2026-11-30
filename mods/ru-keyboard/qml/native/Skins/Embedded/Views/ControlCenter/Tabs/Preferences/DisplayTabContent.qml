import QtQuick 2.12
import QtQuick.Layouts 1.12
import "Entries"
import "Entries/Base" as EntryBase
import Planck 1.0
import "Base"

FlickableTabContent {
    content: [
        ResetPlayedTracks {},
        TrackTitle {},
        TimeFormat {},
        TrackEndWarning {},
        OnAirMode {},
        SyncIndicator {},
        WaveformStyle {},
        TrackOverviewStyle {},
		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Знаков после запятой в BPM") : "Знаков после запятой в BPM")
			values: ["1", "2"]
			currentValue: String(root.scBpmDecimals === 1 ? 1 : 2)
			onSelected: function(index) { root.scCall("bpmDecimals=" + values[index]) }
		}
    ]
}
