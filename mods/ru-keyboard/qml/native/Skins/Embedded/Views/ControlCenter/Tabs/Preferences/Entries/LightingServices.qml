import QtQuick 2.12
import QtQml.Models 2.12
import QtQuick.Layouts 1.12
import "Base"

PrefsConditionalEntry {
    active: Config.integrations.soundSwitch.isLightingIntegrationToggleable
    sourceComponent: SectionWithModel {
        label: (Math.scI18n ? Math.scI18n.t("Освещение") : "Освещение")
        model: ObjectModel {
            SoundSwitch {}
        }
    }
}
