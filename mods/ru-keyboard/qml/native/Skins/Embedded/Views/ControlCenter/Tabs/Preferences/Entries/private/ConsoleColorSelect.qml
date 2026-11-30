import QtQuick 2.0
import Planck 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0
import "../Base"

Column {
    spacing: PrefsComponentSizes.ColumnSpacings.Default

    id: playerColorSelectEntry
    width: parent.width

    Row {
        id: deckRow
        spacing: PrefsComponentSizes.ColumnSpacings.Default

        Repeater {
            id: deckRepeater

            readonly property var deckLeftDecks: Planck.getProperty("/GUI/Decks/DeckLeft/Decks").translator.entries
            onDeckLeftDecksChanged: updateModel()

            readonly property var deckRightDecks: Planck.getProperty("/GUI/Decks/DeckRight/Decks").translator.entries
            onDeckRightDecksChanged: updateModel()

            function updateModel() {
                var entries = []
                Array.prototype.push.apply(entries, deckLeftDecks.slice().reverse())
                Array.prototype.push.apply(entries, deckRightDecks)
                model = entries
            }

            Component.onCompleted: updateModel()

            Column {
                spacing: 2

                Text {
                    width: parent.width
                    height: PrefsComponentSizes.Heights.Default
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Style.font01Color
                    font: Style.fontH3
                    text: (Math.scI18n ? Math.scI18n.t("ДЕКА ") : "ДЕКА ") + modelData
                }

                PlayerColorDeckBox {
                    width: (playerColorSelectEntry.width - deckRepeater.count * deckRow.spacing) / deckRepeater.count
                    height: PrefsComponentSizes.Heights.Default
                    deckLayer: ""
                    playerIndex: modelData - 1
                }
            }
        }
    }
}
