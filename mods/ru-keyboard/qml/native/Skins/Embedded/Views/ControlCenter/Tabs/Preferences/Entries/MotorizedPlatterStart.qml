import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasMotorizedPlatters
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Запуск моторизованного джога") : "Запуск моторизованного джога")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/PlatterMode")
    }
}
