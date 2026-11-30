import QtQuick
import Planck
import UIKit.Style
import "Base"

CCButtonEntry {
    text: (Math.scI18n ? Math.scI18n.t("Дневной режим") : "Дневной режим")
    icon.source: "qrc:/Skins/UIKit/Icons/DayMode.png"
    checked: Style.theme === Style.Theme.Light
    onClicked: Style.toggleTheme()
}
