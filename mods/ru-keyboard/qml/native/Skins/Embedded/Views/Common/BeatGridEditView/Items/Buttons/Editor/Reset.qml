import QtQuick 2.15

import '../../../Base'

GridEditButtonSmall {
    objectName: "BeatGridEditor_ResetButton"
    enabled: viewController.currentDeckState.canResetGrid
    onClicked: viewController.resetGrid()
    text: (Math.scI18n ? Math.scI18n.t("Сброс") : "Сброс")
    icon.source: Qt.resolvedUrl("img/reset.png")
}
