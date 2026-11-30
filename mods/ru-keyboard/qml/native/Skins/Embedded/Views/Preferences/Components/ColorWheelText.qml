import QtQuick 2.0
import airQuick 1.0
import EngineOS.UI.Style 1.0

Text {
    id: colorWheelText

    //readonly property bool layerASelected: false

    signal layerSelectionChanged(bool layerAIsSelected)

    property AIRFont entryFont: AIRFont {
        pointSizeF: 25
        family: root.robotoRegularFontLoader.name
        capitalization: Font.Capitalize
    }

    anchors.centerIn: parent
    text: (Math.scI18n ? Math.scI18n.t("Выбрать") : "Выбрать")
    color: Style.font02Color
    font: entryFont.font
}
