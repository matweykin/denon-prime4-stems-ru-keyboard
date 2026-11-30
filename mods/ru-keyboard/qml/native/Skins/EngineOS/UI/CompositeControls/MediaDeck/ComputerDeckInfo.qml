import QtQuick 2.15

import EngineOS.UI.CompositeControls 1.0
import Planck 1.0

MediaDeckInfo {
    id: deckInfo
    objectName: "ComputerDeck_Info"

    iconurl: "qrc:/Skins/UIKit/Icons/Computer.png"

    title: (Math.scI18n ? Math.scI18n.t("Компьютер") : "Компьютер")
    subTitle: ""
    playEnabled: false
    isPlaying: false
    progressBarLeftText: ""
    progressBarRightText: ""
}
