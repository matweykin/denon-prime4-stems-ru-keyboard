import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

import EngineOS.UI.Style 1.0
import "../../Items"

ColumnLayout {
    spacing: 0

    Spinner {
        id: spinner
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 89
        Layout.bottomMargin: 28
        width: 70
        height: 70
        running: true
    }

    Label {
        text: (Math.scI18n ? Math.scI18n.t("Подождите…") : "Подождите…")
        font: Style.fontH3
        color: Style.font01Color
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: 17
    }

    Label {
        objectName: "searchingPanelText"
        text: "Searching for an\ninternet connection."
        font: Style.fontH1
        color: Style.font02Color
        Layout.alignment: Qt.AlignHCenter
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }
}
