import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: true
    sourceComponent: TimeEntry {
        text: (Math.scI18n ? Math.scI18n.t("Дата") : "Дата")
        onTimeChanged: value = new Date().toLocaleDateString(locale, Locale.LongFormat)
    }
}
