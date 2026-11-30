import QtQuick 2.15

import '../../../Base'

GridEditButtonDefault {
    objectName: "BeatGridEditor_InsertAnchorButton"
    enabled: viewController.currentDeckState.canInsertAnchor
    onClicked: viewController.insertAnchorAtPlayPosition()
    text: (Math.scI18n ? Math.scI18n.t("Добавить Anchor") : "Добавить Anchor")
    icon.source: Qt.resolvedUrl("img/beat-anchor.png")
}
