import QtQuick 2.12
import "Base"

PrefsSliderEntry {
    property bool offAtMinimum
    property bool showMicName

    readonly property string name: showMicName ? `Mic ${index + 1} ` : ""
    readonly property string type: Config.audio.mic.hasGateThreshold ? "Gate" : "Talkover"

    text: root.scT(`Порог ${name}${type}`)
    prop: Planck.getProperty(`/Client/Preferences/Mic${index + 1}Threshold`)
    readonly property int unnormalized: prop ? prop.translator.unnormalized : 0.0
    sliderValueText: unnormalized === prop.translator.minimum && offAtMinimum ? "Off" : prop.translator.string
}
