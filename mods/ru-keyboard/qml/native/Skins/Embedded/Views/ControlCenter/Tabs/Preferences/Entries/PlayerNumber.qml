import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: (Config.device.isPlayer || (typeof root !== "undefined" && root && root.scIsPlayerBoard) || ["JP07", "JP08", "JP13", "JP14"].indexOf(Config.device.name) >= 0)
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Плеер №") : "Плеер №")
        prop: Planck.getProperty("/Client/Preferences/Player")
    }
}
