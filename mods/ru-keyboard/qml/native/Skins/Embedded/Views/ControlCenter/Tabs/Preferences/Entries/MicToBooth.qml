import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.hasBoothOutput && !Config.ui.hasMixerMenu
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: Config.audio.speakerMirrorsBoothChannel ? (Math.scI18n ? Math.scI18n.t("На Booth и колонки") : "На Booth и колонки") : (Math.scI18n ? Math.scI18n.t("На Booth") : "На Booth")
        prop: Planck.getProperty("/Client/Preferences/SendMicBooth")
    }
}
