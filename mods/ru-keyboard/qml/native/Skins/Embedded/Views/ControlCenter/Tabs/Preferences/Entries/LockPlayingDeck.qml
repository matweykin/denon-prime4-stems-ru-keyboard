import QtQuick 2.12
import "Base"

TwoStateTranslatorSwitchEntry {
    text: (Math.scI18n ? Math.scI18n.t("Запретить загрузку в играющую деку") : "Запретить загрузку в играющую деку")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/LockPlayingDeck")
    reverseState: true
}
