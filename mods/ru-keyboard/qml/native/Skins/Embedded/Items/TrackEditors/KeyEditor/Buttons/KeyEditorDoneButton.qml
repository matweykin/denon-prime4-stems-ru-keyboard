import QtQuick 2.0
import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0
import QtQuick.Layouts 1.12
import "../../Base"

Button {
    id: control
    objectName: "KeyDoneButton"
    property real buttonWidth: 200

    background: Rectangle {
        color: down ? Style.active02Color : Style.surface03Color
        radius: TrackEditorComponentSizes.Radii.Default
    }

    text: (Math.scI18n ? Math.scI18n.t("ГОТОВО") : "ГОТОВО")
    icon.color: Style.font01Color
    font: parent.flow === GridLayout.LeftToRight ? Style.fontH2 : Style.fontH4
    onClicked: keyEditor.keyEditorController.onCloseClicked()

    Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
    Layout.fillHeight: true
    Layout.preferredWidth: buttonWidth
    Layout.preferredHeight: 80
    Layout.maximumWidth: parent.width - TrackEditorComponentSizes.Margins.Small * 2
    Layout.maximumHeight: 109
    Layout.leftMargin: parent.flow === GridLayout.LeftToRight
        ? TrackEditorComponentSizes.Margins.Default
        : TrackEditorComponentSizes.Margins.Small
    Layout.rightMargin: Layout.leftMargin
    Layout.topMargin: TrackEditorComponentSizes.Margins.Small
    Layout.bottomMargin: Layout.topMargin
}
