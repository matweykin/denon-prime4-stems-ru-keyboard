import QtQuick 2.0
import Planck 1.0
import airQuick 1.0

import EngineOS.UI.Controls 1.0
import EngineOS.UI.Style 1.0
import "MessageBoxes/Utility"

Item {
    id: splashScreenComponent

    property SplashScreenControllerInterface controller: PlanckGUI.views.splashScreenController
    property SplashScreenViewModelInterface viewModel: controller.viewModel

    property real timeToHoldButton: viewModel.millisecondsLeftUntilUnlock /
        viewModel.millisecondsNeededToHoldButtonToUnlock
    property bool shutDown: viewModel.millisecondsLeftUntilShutdown <= 0.0
    property int wholeSecondsLeftUntilShutdown: Math.min(
        viewModel.millisecondsInitiallyUntilShutdown / 1000.0,
        viewModel.millisecondsLeftUntilShutdown / 1000.0 + 1
    )
    property bool lessThanFiveSecondsUntilShutdown: wholeSecondsLeftUntilShutdown <= 5

    onShutDownChanged: {
        if (shutDown) {
            Planck.quit(QuitReasons.Poweroff)
        }
    }

    Text {
        anchors {
            horizontalCenter: control.horizontalCenter
            bottom: control.top
            bottomMargin: 21
        }
        text: (Math.scI18n ? Math.scI18n.t("Нажмите и удерживайте логотип Engine DJ, чтобы включить устройство") : "Нажмите и удерживайте логотип Engine DJ, чтобы включить устройство")
        color: Style.fontStaticBrightColor
        font: Style.fontDisplay
        visible: !shutDown
    }

    Button {
        id: control
        objectName: "SplashScreenLoaderConfirmationButton"

        anchors {
            horizontalCenter: splashScreenComponent.horizontalCenter
            top: parent.top
            topMargin: 270
        }
        width: 260
        height: 260

        background: Image {
            anchors.fill: parent
            source: lessThanFiveSecondsUntilShutdown
                ? Qt.resolvedUrl("img/logo_red.png")
                : Qt.resolvedUrl("img/logo_green.png")
        }

        onPressed: {
            PlanckGUI.views.splashScreenController.unlockPressed()
        }

        onReleased: {
            PlanckGUI.views.splashScreenController.unlockReleased()
        }

        CircularProgress {
            anchors {
                top: parent.top
                topMargin: -10
                left: parent.left
                leftMargin: -20
            }
            width: 300
            height: 300
            lineWidth: 8
            currentValue: timeToHoldButton
            color: Style.systemGreen01Color
            angleOffset: -Math.PI / 2
        }
    }

    Text {
        anchors {
            top: control.bottom
            topMargin: 210
            horizontalCenter: control.horizontalCenter
        }
        text: 'Unit will automatically shut down in <font color="red">%1</font> second%2'
            .arg(wholeSecondsLeftUntilShutdown)
            .arg(wholeSecondsLeftUntilShutdown !== 1 ? "s" : "")
        color: Style.fontStaticBrightColor
        font: Style.fontDisplay
        visible: lessThanFiveSecondsUntilShutdown && !shutDown
    }
}
