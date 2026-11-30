import QtQuick 2.12
import Planck 1.0
import "Base"

TimeEntry {
    text: (Math.scI18n ? Math.scI18n.t("Дата и время") : "Дата и время")
    property string timeFormat: Planck.timeDateController.timeFormatString
    onTimeChanged: value =
        new Date().toLocaleTimeString(locale, timeFormat) + ",  " + new Date().toLocaleDateString(locale, "d MMM yyyy")

    PrefsEntryButton {
        anchors {
            verticalCenter: parent.verticalCenter
            right: textItem.right
            rightMargin: textItem.contentWidth + PrefsComponentSizes.ColumnSpacings.Wider
        }
		text: (Math.scI18n ? Math.scI18n.t("Время синхронизации") : "Время синхронизации")
		enabled: !root.scDeckList().some(d => { const p = Planck.getProperty("/Engine/Deck" + d + "/PlayState"); return !!(p && p.translator && p.translator.state) })

        onClicked: Planck.timeDateController.activateNtpService()
    }
}
