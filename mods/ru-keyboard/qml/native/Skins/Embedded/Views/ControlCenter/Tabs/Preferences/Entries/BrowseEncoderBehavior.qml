import QtQuick
import "Base"

PrefsConditionalEntry {
    active: Config.device.hasBrowseEncoderBehaviorOptions
    sourceComponent: PrefsStringListTranslatorEntry {
        text: (Math.scI18n ? Math.scI18n.t("Поведение энкодера") : "Поведение энкодера")
        prop: Planck.getProperty("/Client/Preferences/BrowseEncoderBehavior")
        spacing: 32
        rightMargin: 32
    }
}
