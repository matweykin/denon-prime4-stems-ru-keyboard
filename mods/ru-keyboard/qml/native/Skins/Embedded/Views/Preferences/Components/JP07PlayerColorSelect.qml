import QtQuick 2.0
import EngineOS.UI.Style 1.0
import Embedded

Column {
    id: playerColorSelect

    property int currentPlayerIndex: -1
    property int playerIndex: 1

    spacing: 2

    Text {
        width: parent.width
        height: preferences.entryHeight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: playerColorSelect.currentPlayerIndex === playerColorSelect.playerIndex
            ? Style.active01Color
            : Style.font01Color
        font: preferences.entryFont.font
        text: (Math.scI18n ? Math.scI18n.t("ПЛЕЕР ") : "ПЛЕЕР ") + (playerIndex + 1)
    }

    PlayerColorDeckBox {
        width: parent.width
        height: preferences.entryHeight
        deckLayer: "A"
        playerIndex: playerColorSelect.playerIndex
    }

    PlayerColorDeckBox {
        width: parent.width
        height: preferences.entryHeight
        deckLayer: "B"
        playerIndex: playerColorSelect.playerIndex
        visible: Planck.getProperty("/GUI/Decks/Deck/Layer").translator.numEntries === 2
    }
}
