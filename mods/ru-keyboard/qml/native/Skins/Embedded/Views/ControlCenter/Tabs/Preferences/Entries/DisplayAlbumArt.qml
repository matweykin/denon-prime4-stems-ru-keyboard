import QtQuick
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    active: PlanckGUI.views.isPortrait
    enabled: !(PlanckGUI.views.performanceViewController.libraryView?.visible ?? false)

    sourceComponent: SwitchEntry {
        objectName: "Preferences_Entry"

        text: (Math.scI18n ? Math.scI18n.t("Показывать обложку альбома") : "Показывать обложку альбома")
        spacing: 20

        readonly property PerformanceViewDeckControllerInterface deckControl: PlanckGUI.views.performanceViewController
            .deckController

        checked: deckControl.albumArtVisible
        onClicked: deckControl.onDisplayAlbumArtClicked()
    }
}
