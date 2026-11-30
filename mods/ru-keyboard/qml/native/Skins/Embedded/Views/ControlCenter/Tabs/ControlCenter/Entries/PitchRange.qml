import QtQuick 2.12
import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0
import StateMap 1.0
import "Base"
import "Range"

CCConditionalEntry {
    active: Config.ui.controlCenter.showPitchRange
    sourceComponent: Tile {
        width: 816
        height: 104

        StringListTranslatorRangeSelector {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                margins: 16
            }
            deckIndex: 1
        }

        LabelIcon {
            anchors.centerIn: parent
            icon.source: Qt.resolvedUrl("img/icon_range.png")
            icon.color: Style.icon01Color
            text: (Math.scI18n ? Math.scI18n.t("Диапазон Pitch") : "Диапазон Pitch")
            font: Style.fontH2
            spacing: 0
            display: Button.TextUnderIcon
        }

        StringListTranslatorRangeSelector {
            anchors {
                right: parent.right
                top: parent.top
                bottom: parent.bottom
                margins: 16
            }
            deckIndex: 2
        }
    }
}
