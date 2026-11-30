import QtQuick 2.0
import EngineOS.UI.Controls 1.0
import airQuick 1.0

CueEditorButton {
    objectName: "Deck_WaveformOverview_CueEditor_CloseButton"
    text: (Math.scI18n ? Math.scI18n.t("Закрыть") : "Закрыть")
    onClicked: cueEditorController.close()
}
