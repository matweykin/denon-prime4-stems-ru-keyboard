import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Поведение при просмотре коллекции") : "Поведение при просмотре коллекции")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/CollectionBrowseBehavior")
}
