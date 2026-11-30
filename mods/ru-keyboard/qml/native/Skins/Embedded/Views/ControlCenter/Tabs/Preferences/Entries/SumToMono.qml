import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.hasSoftwareSumToMono && !Config.device.hasHardwareSumToMonoSwitch
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Суммировать Main Out в моно") : "Суммировать Main Out в моно")
        prop: Planck.getProperty("/Client/Preferences/SoftwareSumToMono")
    }
}
