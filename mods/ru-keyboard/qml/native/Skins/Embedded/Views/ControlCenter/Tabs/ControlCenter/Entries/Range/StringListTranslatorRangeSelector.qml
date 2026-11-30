import QtQuick 2.12
import StateMap 1.0

RangeSelector {
    property int deckIndex: 1
    property QObjProperty prop: Planck.getProperty(`/Engine/Deck${deckIndex}/SpeedRange`)

    text: root.scT("Дека " + deckIndex)
    icon.color: Planck.getProperty(`/Engine/Deck${deckIndex}/Color`).translator.color
    model: prop.translator.entries
    onSelected: prop.translator.string = value
    currentValue: prop.translator.string
    minSelectableIndex: Planck.getProperty(`/Engine/Deck${deckIndex}/MinimumSelectableSpeedRangeIndex`).translator
        .unnormalized
}
