import QtQuick 2.12
import "Base"

PrefsStringListTranslatorEntry {
    text: (Math.scI18n ? Math.scI18n.t("Поведение Pitch Bend") : "Поведение Pitch Bend")
    prop: Planck.getProperty("/Client/Preferences/Profile/Application/PitchBendBehavior")
}
