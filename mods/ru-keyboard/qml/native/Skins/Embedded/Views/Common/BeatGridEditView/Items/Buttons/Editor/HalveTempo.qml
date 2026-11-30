import QtQuick 2.15

import '../../../Base'

GridEditButtonDefault {
    objectName: "BeatGridEditor_HalveTempoButton"
    enabled: viewController.currentDeckState.canHalveTempo
    onClicked: viewController.halveTempo()
    text: (Math.scI18n ? Math.scI18n.t("Уменьшить BPM вдвое") : "Уменьшить BPM вдвое")
    icon.source: Qt.resolvedUrl("img/divide.png")
}
