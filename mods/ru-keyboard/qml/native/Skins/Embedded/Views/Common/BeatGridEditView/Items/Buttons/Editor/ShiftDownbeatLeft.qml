import QtQuick 2.15

import '../../../Base'

GridEditButtonDefault {
    objectName: "BeatGridEditor_ShiftDownbeatLeftButton"
    enabled: viewController.currentDeckState.canShiftDownbeatLeft
    onClicked: viewController.shiftDownbeatBackwards()
    text: (Math.scI18n ? Math.scI18n.t("Сдвинуть Downbeat влево") : "Сдвинуть Downbeat влево")
    icon.source: Qt.resolvedUrl("img/shiftdownbeat-backward.png")
}
