import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: true
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Связать управление Beat Jump и размером Loop") : "Связать управление Beat Jump и размером Loop")
        prop: Planck.getProperty("/Client/Preferences/Profile/Application/LinkBeatJumpLoopSize")
    }
}
