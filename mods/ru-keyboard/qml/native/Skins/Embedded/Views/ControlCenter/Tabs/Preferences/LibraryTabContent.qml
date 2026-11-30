import QtQuick 2.12
import QtQuick.Layouts 1.12
import "Entries"
import "Entries/Base" as EntryBase
import Planck 1.0
import "Base"

FlickableTabContent {
    content: [
        StemsList {},
		Text {
			visible: !(typeof root !== "undefined" && root && root.scIsAZ04)
			Layout.fillWidth: true
			leftPadding: 24; rightPadding: 24
			wrapMode: Text.WordWrap
			color: "#9a9a9a"
			font.pixelSize: 16
			text: root.scLanStemsLine(root.scLanStemsInfo, root.scLang)
		},
        KeyNotation {},
        KeyFilter {},
        BPMRange {},
        BPMFilterTolerance {},
        CollectionBrowseBehavior {},
		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("OmniSource (накопители в Streaming)") : "OmniSource (накопители в Streaming)")
			checkedExternally: !!root.scOmniSource
			onClicked: root.scCall("omniSource=" + (root.scOmniSource ? 0 : 1))
		},

		EntryBase.SwitchEntry {
			text: (Math.scI18n ? Math.scI18n.t("Волновая форма в списке треков") : "Волновая форма в списке треков")
			checkedExternally: !!root.scTracklistWaveform
			onClicked: root.scCall("tracklistWaveform=" + (root.scTracklistWaveform ? 0 : 1))
		}
    ]
}
