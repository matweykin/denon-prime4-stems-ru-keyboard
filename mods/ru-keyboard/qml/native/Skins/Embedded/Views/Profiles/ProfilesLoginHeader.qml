import QtQuick 2.15
import QtQuick.Layouts 1.15

import Planck 1.0
import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0
import "../../Items/Base"
import "../WifiSelect"

Item {
    property var controller: Planck.librarianController.profilesLoginController
    readonly property var streamingInterfaceController: Planck.librarianController.streamingInterfaceController
    property alias active: headerLoader.active
    property alias showCloseButton: headerLoader.showCloseButton

    height: 95

    Component {
        id: profilesLoginHeader
        OverlayHeader {
            title: (Math.scI18n ? Math.scI18n.t("Профили Engine DJ") : "Профили Engine DJ")
            objectName: "ProfilesLoginHeader"
            titleComponentAttachment: null
            closeButtonVisible: headerLoader.showCloseButton
            onCrossClicked: {
                if (controller.streamingProvider !== null) {
                    streamingInterfaceController.selectSourceProvider(controller.streamingProvider.name)
                }
                controller.showDialog = false
                controller.selectedView = ProfilesLoginController.Idle
            }
        }
    }

    Component {
        id: showStreamingProviderLoginHeader
        OverlayHeader {
            objectName: "StreamingProviderLoginHeader"
            titleComponentAttachment: null
            closeButtonVisible: headerLoader.showCloseButton
            onCrossClicked: {
                if (controller.selectedView === ProfilesLoginController.StreamingProviderPairing) {
                    streamingInterfaceController.cancelPairing()
                    streamingInterfaceController.restorePreviouslySelectedSource()
                }
                controller.showDialog = false
                controller.selectedView = ProfilesLoginController.Idle
            }
        }
    }

    Component {
        id: wifiHeader
        WifiSelectHeader {
            onCrossClicked: controller.selectedView = ProfilesLoginController.ProfilesPairing
        }
    }

    states: [
        State {
            name: "showProfileLogin"
            when: controller.selectedView === ProfilesLoginController.ProfilesPairing
            PropertyChanges {
                target: headerLoader
                sourceComponent: profilesLoginHeader
            }
        },
        State {
            name: "showStreamingProviderLogin"
            when: controller.selectedView === ProfilesLoginController.StreamingProviderPairing
            PropertyChanges {
                target: headerLoader
                sourceComponent: showStreamingProviderLoginHeader
            }
        },
        State {
            name: "showWifi"
            when: controller.selectedView === ProfilesLoginController.WifiSelect
            PropertyChanges {
                target: headerLoader
                sourceComponent: wifiHeader
            }
        },
        State {
            name: "showSuccess"
            when: controller.selectedView === ProfilesLoginController.ProfilesSuccess
            PropertyChanges {
                target: headerLoader
                sourceComponent: profilesLoginHeader
            }
        }
    ]

    Loader {
        id: headerLoader
        anchors.fill: parent
        active: true
        property bool showCloseButton: true
    }
}
