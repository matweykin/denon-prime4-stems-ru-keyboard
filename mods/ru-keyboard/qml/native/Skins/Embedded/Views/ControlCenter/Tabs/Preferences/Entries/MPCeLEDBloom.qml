import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasQuadPads
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Эффект свечения LED пэдов MPCe") : "Эффект свечения LED пэдов MPCe")
        prop: Planck.getProperty("/Client/Preferences/MPCeLEDBloom")
    }
}
