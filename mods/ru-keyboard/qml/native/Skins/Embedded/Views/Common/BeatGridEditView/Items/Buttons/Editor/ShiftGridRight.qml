import QtQuick 2.15

import '../../../Base'

GridEditButtonDefault {
    objectName: "BeatGridEditor_ShiftGridRightButton"
    enabled: viewController.currentDeckState.canShiftGridRight
    onPressedChanged: viewController.setShiftingGridRight(pressed)
    text: (Math.scI18n ? Math.scI18n.t("Сдвинуть вправо") : "Сдвинуть вправо")
    icon.source: Qt.resolvedUrl("img/next-beat.png")
}
