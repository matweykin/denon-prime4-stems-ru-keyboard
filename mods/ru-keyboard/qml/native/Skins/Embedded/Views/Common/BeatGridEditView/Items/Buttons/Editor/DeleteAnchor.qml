import QtQuick 2.15

import '../../../Base'

GridEditButtonDefault {
    objectName: "BeatGridEditor_DeleteAnchorButton"
    enabled: viewController.currentDeckState.canDeleteAnchor
    onClicked: viewController.deleteAnchorAtPlayPosition()
    text: (Math.scI18n ? Math.scI18n.t("Удалить Anchor") : "Удалить Anchor")
    icon.source: Qt.resolvedUrl("img/delete-beat-anchor.png")
}
