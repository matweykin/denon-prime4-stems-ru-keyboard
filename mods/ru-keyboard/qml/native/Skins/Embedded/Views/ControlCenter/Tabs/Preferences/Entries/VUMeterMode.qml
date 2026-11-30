import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasVUMeterCombo
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Режим индикатора уровня") : "Режим индикатора уровня")
        prop: Planck.getProperty("/Client/Preferences/VUMeterMode")
    }
}
