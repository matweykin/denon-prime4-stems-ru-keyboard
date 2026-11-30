import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: !Config.ui.hasMixerMenu &&
        (Config.audio.mic.hasMic1 || Config.audio.mic.hasMic2 || Config.audio.mic.hasAuxMic2 || Config.device.isJC11)
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("На наушники") : "На наушники")
        prop: Planck.getProperty("/Client/Preferences/SendMicToHeadphones")
    }
}
