import QtQuick 2.15
import QtQuick.Layouts 1.12
import EngineOS.UI.Style 1.0
import Planck 1.0
import UIKit.Elements 1.0

ColumnLayout {
    id: crossfaderAssign
    objectName: "ChannelSection_CrossfaderAssign"

    // This is required, but we can't use `required` because it breaks
    // the nested repeater `modelData` shadowing (see QTBUG-107848)
    property MixerMenuChannelSection controller

    spacing: 16

    Header3 {
        text: (Math.scI18n ? Math.scI18n.t("Назначение кроссфейдера") : "Назначение кроссфейдера")
    }

    RadioSlider {
        objectName: "CrossfaderAssign_RadioSlider"
        Layout.fillWidth: true

        activeColor: Style.active01Color
        activeTextColor: Style.fontInverted02Color

        values: crossfaderAssign.controller.crossfaderAssigns
        valueWidth: width / values.length
        currentValue: crossfaderAssign.controller.currentCrossfaderAssign
        onValueSelected: crossfaderAssign.controller.selectCrossfaderAssign(values.indexOf(selectedValue))
    }
}
