import QtQuick 2.12
import QtQuick.Layouts 1.12
import "Entries"
import "Entries/Base" as EntryBase
import Planck 1.0
import "Base"

FlickableTabContent {
    content: [LockPlayingDeck {}, NeedleLock {}, PadLock {}, KeyAdjust {},
		EntryBase.ListEntry {
			text: (Math.scI18n ? Math.scI18n.t("Допуск защиты Sync") : "Допуск защиты Sync")
			readonly property var ids: [0, 10, 15, 20]
			values: ["Off", "10%", "15%", "20%"]
			currentValue: values[Math.max(0, ids.indexOf(root.scSyncGuardPct))]
			onSelected: function(index) { root.scCall("syncGuardPct=" + ids[index]) }
		}]
}
