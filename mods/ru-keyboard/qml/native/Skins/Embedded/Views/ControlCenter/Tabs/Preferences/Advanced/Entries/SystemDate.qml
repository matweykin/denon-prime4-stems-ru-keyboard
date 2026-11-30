import QtQuick 2.12
import "../../Entries/Base"

TimeEntry {
    text: (Math.scI18n ? Math.scI18n.t("Системная дата") : "Системная дата")
    onTimeChanged: value = new Date().toString()
}
