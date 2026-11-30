import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    visible: Config.device.hasKeyAdjustButtons
    text: (Math.scI18n ? Math.scI18n.t("Регулировка тональности") : "Регулировка тональности")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/KeyAdjust")
}
