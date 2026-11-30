import QtQuick 2.15
import QtQuick.Layouts 1.12
import Planck 1.0
import UIKit.Elements 1.0

ColumnLayout {
    id: inputSelect

    // This is required, but we can't use `required` because it breaks
    // the nested repeater `modelData` shadowing (see QTBUG-107848)
    property MixerMenuChannelSection controller
    // SC LIVE 4 Bluetooth/Computer routes are unverified. Keep native indices
    // when filtering the visible options, including the original icon mapping.
    readonly property var scInputIndexes: {
        const result = []
        if (controller) for (let i = 0; i < controller.inputs.length; i++) {
            const name = controller.inputs[i]
            if (Config.device.name !== "JP21" || name === "Engine" || name === "Line In") result.push(i)
        }
        return result
    }
    readonly property string scAuxChannel: Config.device.name === "JP21" && Config.audio.hasSoftwareLineIn && inputSelect.controller
        ? (String(inputSelect.controller.title).match(/[34]/) || [""])[0] : ""
    readonly property var scAuxLine: scAuxChannel ? Planck.getProperty("/Engine/Mixer/Channel" + scAuxChannel + "/Line") : null
    readonly property bool scAuxLineActive: !!scAuxLine && !!scAuxLine.translator && scAuxLine.translator.state

    Layout.fillWidth: true

    spacing: 16

    Header3 {
        text: root.scT((Math.scI18n ? Math.scI18n.t("Вход") : "Вход"))
    }

    DropDownButton {
        objectName: "InputSelect_DropDownButton"
        labelText: root.scT(inputSelect.scAuxLineActive ? (Math.scI18n ? Math.scI18n.t("Line In") : "Line In") : inputSelect.controller.currentInput)
        layoutDirection: Qt.RightToLeft

        onOptionSelected: index => {
            const nativeIndex = inputSelect.scInputIndexes[index]
            inputSelect.controller.selectInput(nativeIndex)
            // An empty channel's native currentInput can remain Engine while
            // Line is true. Clear that native switch explicitly on Engine.
            if (scAuxLine && scAuxLine.translator && inputSelect.controller.inputs[nativeIndex] === "Engine")
                scAuxLine.translator.state = false
        }

        options: ListModel {
            Component.onCompleted: {
                for (var i = 0; i < inputSelect.scInputIndexes.length; i++) {
                    append({
                        optionName: root.scT(inputSelect.controller.inputs[inputSelect.scInputIndexes[i]]),
                        optionIcon: inputSelect.controller.inputIcons[inputSelect.scInputIndexes[i]],
                    })
                }
            }
        }
    }
}
