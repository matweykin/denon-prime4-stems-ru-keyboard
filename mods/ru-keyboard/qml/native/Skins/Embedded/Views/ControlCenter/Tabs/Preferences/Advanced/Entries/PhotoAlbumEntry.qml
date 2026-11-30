import QtQuick 2.12
import Planck 1.0
import "../../Entries/Base"

PrefsConditionalEntry {
    active: Planck.isInternalBuild()
    sourceComponent: PrefsButtonEntry {
        text: "Режим фотоальбома"
        buttonText: (Math.scI18n ? Math.scI18n.t("Начать") : "Начать")

        onClicked: PlanckGUI.views.photoAlbumView.startPressed()
        onPressAndHold: PlanckGUI.views.photoAlbumView.startPressedAndHeld()
    }
}
