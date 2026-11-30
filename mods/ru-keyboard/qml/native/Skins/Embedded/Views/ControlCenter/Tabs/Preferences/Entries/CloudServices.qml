import QtQuick 2.12
import "Base"

SectionWithModel {
    label: (Math.scI18n ? Math.scI18n.t("Облако") : "Облако")
    model: Planck.librarianController.streamingInterfaceController.providerModel
    delegate: SwitchEntry {
        text: provider.displayName
        icon {
            source: isEaasService ? "" : `qrc:/Skins/UIKit/Icons/Source${provider.name}.png`
        }
        visible: isCloudService
        checked: provider.integrated
        onClicked: provider.integrated = !provider.integrated
    }
}
