import QtQuick 2.0
import Planck 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0

import Common
import "../../Items/Base"

DialogBase {
    id: dialog
    modal: false

    property alias entries: entriesLoader.sourceComponent

    property AIRFont headlineFont: AIRFont {
        pointSizeF: 28
        family: root.robotoRegularFontLoader.name
    }

    property AIRFont entryFont: AIRFont {
        pointSizeF: 20
        family: root.robotoRegularFontLoader.name
        capitalization: Font.Capitalize
    }

    property AIRFont entryButtonFont: AIRFont {
        pointSizeF: 16
        family: root.robotoMediumFontLoader.name
        capitalization: Font.AllUppercase
    }

    property AIRFont inlineButtonFont: AIRFont {
        pointSizeF: 16
        family: root.robotoMediumFontLoader.name
        capitalization: Font.AllUppercase
    }

    readonly property real entryLeftMargin: 20
    readonly property real entryRightMargin: 20
    readonly property real entryHeight: 70

    ActionTranslatorStateChangeNotifier {
        prop: Planck.getProperty("/GUI/CloseDialogs")
        onChanged: dialog.close()
        enabled: true
    }

    Rectangle {
        anchors.fill: parent
        color: Style.opaqueBase01Color
    }

    RectangularGlow {
        id: effect
        opacity: 0.8
        anchors.fill: box
        glowRadius: 35
        spread: 0.1
        color: Style.shadow01Color
    }

    Rectangle {
        id: box
        width: layout.width + 70
        height: layout.height + 70
        anchors.centerIn: parent
        color: Style.surface02Color

        AIRMouseEventBlocker {}

        PreferenceOverlayLayout {
            id: layout
            anchors.centerIn: parent
            width: PlanckGUI.views.controlCenter.narrow ? 700 : 800

            Loader {
                id: entriesLoader
                width: parent.width
            }

            Item {
                width: 1
                height: 40
            }

            PreferenceOverlayEntryButton {
                objectName: "PreferenceOverlayCloseButton"
                anchors.horizontalCenter: parent.horizontalCenter
                text: (Math.scI18n ? Math.scI18n.t("ЗАКРЫТЬ") : "ЗАКРЫТЬ")
                font: dialog.entryButtonFont.font
                onClicked: dialog.close()
            }
        }
    }
}
