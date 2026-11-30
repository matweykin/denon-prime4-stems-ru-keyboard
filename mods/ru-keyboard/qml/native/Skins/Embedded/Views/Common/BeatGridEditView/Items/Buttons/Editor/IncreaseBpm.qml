import QtQuick 2.15

import '../../../Base'

GridEditButtonDefault {
    objectName: "BeatGridEditor_IncreaseBpmButton"
    enabled: viewController.currentDeckState.canIncreaseBpm
    onPressedChanged: viewController.setIncreasingBpm(pressed)
    text: (Math.scI18n ? Math.scI18n.t("Увеличить BPM") : "Увеличить BPM")
    icon.source: Qt.resolvedUrl("img/plus.png")
}
