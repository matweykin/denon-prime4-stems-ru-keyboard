import QtQuick 2.0
import EngineOS.UI.Style 1.0
import "../Base"

Column {
    id: playerColorSelect

    property int currentPlayerIndex: -1
    property int playerIndex: 1

    spacing: PrefsComponentSizes.ColumnSpacings.Default

    Text {
        width: parent.width
        height: PrefsComponentSizes.Heights.Default
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: playerColorSelect.currentPlayerIndex === playerColorSelect.playerIndex
            ? Style.active01Color
            : Style.font01Color
        font: Style.fontH3
        text: (Math.scI18n ? Math.scI18n.t("ПЛЕЕР ") : "ПЛЕЕР ") + (playerIndex + 1)
    }

    PlayerColorDeckBox {
        width: parent.width
        height: PrefsComponentSizes.Heights.Default
        deckLayer: "A"
        playerIndex: playerColorSelect.playerIndex
    }

    PlayerColorDeckBox {
        width: parent.width
        height: PrefsComponentSizes.Heights.Default
        deckLayer: "B"
        playerIndex: playerColorSelect.playerIndex
        readonly property var scLayerTr: {
            const p = Planck.getProperty("/GUI/Decks/Deck/Layer")
            if (p && p.translator) return p.translator
            const role = typeof root !== "undefined" && root && root.scFourDeckRole ? root.scFourDeckRole : ""
            if (!role) return null
            const fb = Planck.getProperty(role === "24" || role === "2" ? "/GUI/Decks/DeckRight/Layer" : "/GUI/Decks/DeckLeft/Layer")
            return fb && fb.translator ? fb.translator : null
        }
        visible: !!scLayerTr && scLayerTr.numEntries === 2
    }
}
