import QtQuick 2.15
import QtQuick.Layouts 1.15

import Planck 1.0
import UIKit.Style
import "../../Items/Base"

OverlayHeader {
    objectName: "WifiSelectHeader"
    title: "Wi‑Fi"
    titleChecked: Planck.librarianController.wifiController.isWifiEnabled
    onTitleClicked: Planck.librarianController.wifiController.toggleWifi()
    hintVisible: true
    hintTinted: true
    hint: (Math.scI18n ? Math.scI18n.t("Подключитесь к Wi‑Fi, чтобы получать обновления и новые функции.") : "Подключитесь к Wi‑Fi, чтобы получать обновления и новые функции.")
}
