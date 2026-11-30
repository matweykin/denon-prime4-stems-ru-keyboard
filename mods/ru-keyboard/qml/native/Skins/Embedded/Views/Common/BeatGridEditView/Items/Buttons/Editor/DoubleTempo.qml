import QtQuick 2.15

import '../../../Base'

GridEditButtonDefault {
    objectName: "BeatGridEditor_DoubleTempoButton"
    enabled: viewController.currentDeckState.canDoubleTempo
    onClicked: viewController.doubleTempo()
    text: (Math.scI18n ? Math.scI18n.t("Удвоить BPM") : "Удвоить BPM")
    icon.source: Qt.resolvedUrl("img/multiply.png")
}
