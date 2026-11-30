import QtQuick 2.12
import UIKit.Elements 1.0
import UIKit.Icons 1.0 as Icons
import EngineOS.UI.Style 1.0

SecondaryButton {
    property bool hasShorterScreen: false

    labelText: (Math.scI18n ? Math.scI18n.t("Дополнительно") : "Дополнительно")
    labelFont: Style.fontH1
    iconItem: Icons.Settings {}
    iconSize: hasShorterScreen
        ? 26
        : 38 // For non-JP22: the design provides the glyph of 24px without any margins, but the icon image has 7px of empty space around it.
    implicitHeight: hasShorterScreen ? 60 : 80
    implicitWidth: hasShorterScreen ? 180 : 233
    surfaceColor: Style.surface02Color
    margin: 24
}
