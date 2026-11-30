import QtQuick

import EngineOS.UI.Style 1.0
import Planck 1.0

import "../Profiles"
import "../../Items/Base"

OverlayContent {
    id: onBoardingProfileLogin

    property bool done: false

    property ProfilesLoginController controller: Planck.librarianController.profilesLoginController
    property bool showCloseButton: false
    property bool outOfBoxUpdateActive: PlanckGUI.views.outOfBoxUpdateScreenShowing

    onOutOfBoxUpdateActiveChanged: {
        if (!outOfBoxUpdateActive) {
            if (controller.selectedView === ProfilesLoginController.StreamingProviderPairing) {
                streamingInterfaceController.cancelPairing()
                streamingInterfaceController.restorePreviouslySelectedSource()
            }
            controller.showDialog = false
            controller.selectedView = ProfilesLoginController.Idle
            onBoardingProfileLogin.done = true
        }
    }

    Connections {
        target: controller
        function onShowProfileChanged() {
            if (controller.showProfile) {
                abort()
            }
        }
    }

    function abort() {
        done = true
        controller.selectedView = ProfilesLoginController.Idle
    }

    headerComponent: ProfilesLoginHeader {
        height: 0
        active: false
        showCloseButton: false
    }
    contentComponent: ProfilesLoginContent {
        active: !controller.tokenLoaded
    }

    SecretTapArea {}

    Component.onCompleted: {
        if (!outOfBoxUpdateActive) {
            if (controller.streamingProvider !== null) {
                streamingInterfaceController.selectSourceProvider(controller.streamingProvider.name)
            }
            controller.showDialog = false
            controller.selectedView = ProfilesLoginController.Idle
            onBoardingProfileLogin.done = true
        }
        if (controller.tokenLoaded) {
            done = true
            controller.selectedView = ProfilesLoginController.Idle
        } else {
            controller.selectedView = ProfilesLoginController.ProfilesPairing
        }
    }

    Text {
        text: (Math.scI18n ? Math.scI18n.t("Пропустить вход в профиль") : "Пропустить вход в профиль")
        font: Style.fontH1Underline
        color: Style.font01Color
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 40

        MouseArea {
            anchors.fill: parent
            onClicked: {
                onBoardingProfileLogin.done = true
            }
        }
    }

    states: [
        State {
            name: "showWifi"
            when: controller.selectedView === ProfilesLoginController.WifiSelect
            PropertyChanges {
                target: onBoardingProfileLogin
                showCloseButton: true
            }
            PropertyChanges {
                target: onBoardingView
                cancelButtonVisible: false
            }
        },
        State {
            name: "showSuccess"
            when: controller.selectedView === ProfilesLoginController.ProfilesSuccess
            PropertyChanges {
                target: onBoardingView
                cancelButtonText: "Done"
                cancelButtonColor: Style.active01Color
                cancelButtonTextColor: Style.surface01Color
                showCheckBox: false
            }
        }
    ]
}
