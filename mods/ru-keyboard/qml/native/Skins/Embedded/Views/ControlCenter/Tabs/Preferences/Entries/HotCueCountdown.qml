import QtQuick 2.12

import "Base"

PrefsConditionalEntry {
    active: Config.device.centerWheelDisplay.hasLedDisplays
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Обратный отсчёт до Hot Cue") : "Обратный отсчёт до Hot Cue")
        prop: Planck.getProperty("/Client/Preferences/HotCueCountdown")
    }
}
