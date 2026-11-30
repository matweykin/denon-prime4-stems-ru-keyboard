import QtQuick 2.15
import QtQuick.Layouts 1.12
import Planck 1.0
import UIKit.Elements 1.0

ColumnLayout {
    id: fxAssign

    // This is required, but we can't use `required` because it breaks
    // the nested repeater `modelData` shadowing (see QTBUG-107848)
    property MixerMenuChannelSection controller

    Layout.fillWidth: true

    spacing: 16

    Header3 {
        text: (Math.scI18n ? Math.scI18n.t("Назначение FX") : "Назначение FX")
    }

    MultiSelectRadioButton {
        objectName: "FxAssign_MultiSelectRadioButton"
        Layout.fillWidth: true

        values: fxAssign.controller.fxBanks
        selectedValues: fxAssign.controller.currentFxBank
        onValueSelected: fxAssign.controller.selectFxBank(selectedValue)
    }
}
