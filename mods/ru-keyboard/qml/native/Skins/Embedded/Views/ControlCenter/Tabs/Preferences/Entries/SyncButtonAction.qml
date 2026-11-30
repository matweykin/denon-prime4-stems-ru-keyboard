import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Действие кнопки Sync") : "Действие кнопки Sync")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/SyncButtonAction")
}
