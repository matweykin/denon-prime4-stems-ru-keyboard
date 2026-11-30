import QtQuick 2.12
import "Base"

TwoStateTranslatorSwitchEntry {
    text: (Math.scI18n ? Math.scI18n.t("Блокировка пэдов") : "Блокировка пэдов")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/PadLock")
}
