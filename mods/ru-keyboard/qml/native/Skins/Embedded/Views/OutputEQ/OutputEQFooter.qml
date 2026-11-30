import QtQuick 2.15
import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0

import Planck 1.0

Item {
    id: footer
    objectName: "OutputEqualizer_Footer"

    property OutputEQViewControllerInterface view

    Button {
        anchors.centerIn: parent
        width: 100
        height: 56
        text: (Math.scI18n ? Math.scI18n.t("Сброс") : "Сброс")
        background: Rectangle {
            color: Style.surface03Color
            radius: height / 2
        }
        onClicked: footer.view.resetValues()
        enabled: view.isSelectedEQChannelEnabled
    }
}
