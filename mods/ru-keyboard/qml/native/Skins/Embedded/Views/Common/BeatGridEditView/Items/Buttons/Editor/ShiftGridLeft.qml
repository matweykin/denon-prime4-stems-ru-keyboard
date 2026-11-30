import QtQuick 2.15

import '../../../Base'

GridEditButtonDefault {
    objectName: "BeatGridEditor_ShiftGridLeftButton"
    enabled: viewController.currentDeckState.canShiftGridLeft
    onPressedChanged: viewController.setShiftingGridLeft(pressed)
    text: (Math.scI18n ? Math.scI18n.t("Сдвинуть влево") : "Сдвинуть влево")
    icon.source: Qt.resolvedUrl("img/previous-beat.png")
}
