import QtQuick 2.12
import Planck 1.0
import "Base"

PrefsConditionalEntry {
    active: Planck.stemsFxFeature && Config.device.hasStemsOverrideButtons
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("FX вокала / инструментала") : "FX вокала / инструментала")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/StemFxBehavior")
    }
}
