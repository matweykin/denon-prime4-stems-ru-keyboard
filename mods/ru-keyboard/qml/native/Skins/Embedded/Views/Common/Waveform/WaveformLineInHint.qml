import QtQuick 2.9
import airQuick 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0

Rectangle {
    anchors.fill: parent
    anchors.leftMargin: Config.device.isPlayer ? 36 : 24
    color: Style.surface01Color
    readonly property QObjProperty pLine: Planck.getProperty(`/Engine/Mixer/Channel${deckIndex}/Line`)
    visible: deckIndex >= 1 && pLine.translator && pLine.translator.state && !(typeof root !== "undefined" && root && root.scShadowVisible && root.scShadowVisible(deckIndex) && root.scShadowData(deckIndex).lineIn)
    opacity: visible ? 1 : 0.0

    property int deckIndex

    AIRMouseEventBlocker {}
    Text {
        anchors.centerIn: parent
        width: parent.width - 24
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        visible: typeof root !== "undefined" && !!root && ((root.scShadowLineMask >> deckIndex) & 1) === 1
        color: "#9a9a9a"
        font.pixelSize: 16
        text: (Math.scI18n ? Math.scI18n.t("В режиме All Engine Mode волновая форма CDJ не отображается на Line In.") : "В режиме All Engine Mode волновая форма CDJ не отображается на Line In.")
    }
}
