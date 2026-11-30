import QtQuick 2.12
import "Base"

TwoStateTranslatorSwitchEntry {
    text: (Math.scI18n ? Math.scI18n.t("Фиксация иглы") : "Фиксация иглы")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/NeedleLock")
}
