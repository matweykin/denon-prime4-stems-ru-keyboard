import QtQuick 2.15
import EngineOS.UI.Style 1.0

import '../../../Base'

GridEditButtonSmall {
    objectName: "BeatGridEditor_LockButton"
    onClicked: viewController.toggleLock()
    text: viewController.isLocked ? (Math.scI18n ? Math.scI18n.t("Заблокировано") : "Заблокировано") : (Math.scI18n ? Math.scI18n.t("Заблокировать") : "Заблокировать")
    icon.source: viewController.isLocked ? Qt.resolvedUrl("img/lock.png") : Qt.resolvedUrl("img/lock-unlocked.png")
    iconColorOverride: viewController.lockFlashState ? Style.icon02Color : undefined
}
