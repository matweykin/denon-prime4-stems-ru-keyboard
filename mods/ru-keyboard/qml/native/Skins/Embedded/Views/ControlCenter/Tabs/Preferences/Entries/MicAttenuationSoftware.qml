import QtQuick 2.12
import QtQuick.Layouts 1.12
import "Base"

PrefsConditionalEntry {
    id: entry
    active: Config.audio.mic.attenuation === "Software"
    readonly property int numberOfSliders: Config.audio.mic.hasMic2 || Config.audio.mic.hasAuxMic2 ? 2 : 1
    sourceComponent: ColumnLayout {
        spacing: PrefsComponentSizes.ColumnSpacings.Default

        Repeater {
            model: entry.numberOfSliders

            PrefsSliderEntry {
                readonly property string micNumber: entry.numberOfSliders > 1 ? ` ${index + 1}` : ""
                text: root.scT(`Ослабление сигнала Mic ${micNumber}`)
                prop: Planck.getProperty(`/Client/Preferences/Mic${index + 1}Attenuation`)
            }
        }
    }
}
