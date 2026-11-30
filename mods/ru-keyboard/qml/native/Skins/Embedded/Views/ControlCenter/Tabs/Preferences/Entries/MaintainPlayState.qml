import QtQuick 2.12
import "Base"

TwoStateTranslatorSwitchEntry {
    text: (Math.scI18n ? Math.scI18n.t("Сохранять состояние воспроизведения при загрузке") : "Сохранять состояние воспроизведения при загрузке")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/MaintainPlayState")
}
