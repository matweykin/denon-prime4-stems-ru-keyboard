import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.hasPreview
    sourceComponent: TwoStateTranslatorSwitchEntry {
        text: (Math.scI18n ? Math.scI18n.t("Предпрослушивание трека") : "Предпрослушивание трека")
        prop: Planck.getProperty("/Client/Librarian/Preview/Enabled")
    }
}
