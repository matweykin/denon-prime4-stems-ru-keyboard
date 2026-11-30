import QtQuick 2.12
import Planck 1.0

import EngineOS.UI.Style 1.0
import "../Entries"
import "../Entries/Base"
import "../Base"

FlickableTabContent {
    content: [
        PrefsButtonEntry {
            text: "Нажмите, чтобы перезапустить и применить изменения"
            buttonText: (Math.scI18n ? Math.scI18n.t("Перезапустить") : "Перезапустить")
            buttonVisible: true
            onClicked: {
                Planck.quit(QuitReasons.FeatureUnlocked)
            }
        },
        PrefsButtonEntry {
            text: "Нажмите, чтобы перезагрузить интерфейс"
            buttonText: (Math.scI18n ? Math.scI18n.t("Перезагрузить") : "Перезагрузить")
            buttonVisible: true
            onClicked: {
                PlanckGUI.loadPlanckUI()
            }
        },
        PrefsHeadline {
            visible: unreleasedFeatureList.visible && unreleasedFeatureList.count > 0
            text: "НЕВЫПУЩЕННЫЕ ФУНКЦИИ"
        },
        Repeater {
            id: unreleasedFeatureList
            model: Planck.getUnreleasedFeatureList()
            visible: Planck.isInternalBuild()

            TwoStateTranslatorSwitchEntry {
                readonly property string path: "/Feature/Unreleased/" + modelData
                text: modelData
                textColor: Planck.getProperty(path + "/Flag").translator.state
                    ? Style.systemGreen01Color
                    : Style.systemRed01Color
                prop: Planck.getProperty(path + "/Switch")

                Rectangle {
                    visible: license.text.length > 0
                    anchors {
                        right: parent.right
                        rightMargin: 163
                        verticalCenter: parent.verticalCenter
                    }
                    width: 60
                    height: 35
                    color: Style.surface02Color

                    Text {
                        id: license
                        readonly property var lock: Planck.getProperty("/Feature/SKU/" + text).translator
                        readonly property var sku: Planck.getProperty(path + "/SKU").translator
                        anchors.centerIn: parent
                        text: sku ? sku.string : ""
                        color: !lock
                            ? Style.font01Color
                            : lock.state
                              ? Style.systemRed01Color
                              : Style.systemGreen01Color
                    }
                }
            }
        },
        PrefsHeadline {
            visible: releasableFeatureList.visible && releasableFeatureList.count > 0
            text: "ФУНКЦИИ ДЛЯ ВЫПУСКА (ТОЛЬКО ЧТЕНИЕ)"
        },
        Repeater {
            id: releasableFeatureList
            model: Planck.getReleasableFeatureList()
            visible: Planck.isInternalBuild()

            SwitchEntry {
                readonly property string path: "/Feature/Releasable/" + modelData
                text: modelData
                textColor: Planck.getProperty(path + "/Flag").translator.state
                    ? Style.systemGreen01Color
                    : Style.systemRed01Color
                checkedExternally: Planck.getProperty(path + "/Switch").translator.state
                onClicked: {
                }

                Rectangle {
                    visible: license.text.length > 0
                    anchors {
                        right: parent.right
                        rightMargin: 163
                        verticalCenter: parent.verticalCenter
                    }
                    width: 60
                    height: 35
                    color: Style.surface02Color

                    Text {
                        id: license
                        readonly property var lock: Planck.getProperty("/Feature/SKU/" + text).translator
                        readonly property var sku: Planck.getProperty(path + "/SKU").translator
                        anchors.centerIn: parent
                        text: sku ? sku.string : ""
                        color: !lock
                            ? Style.font01Color
                            : lock.state
                              ? Style.systemRed01Color
                              : Style.systemGreen01Color
                    }
                }
            }
        },
        PrefsHeadline {
            visible: releasedFeatureList.count > 0
            text: "ВЫПУЩЕННЫЕ ФУНКЦИИ (ТОЛЬКО ЧТЕНИЕ)"
        },
        Repeater {
            id: releasedFeatureList
            model: Planck.getReleasedFeatureList()

            PrefsValueEntry {
                readonly property string path: "/Feature/Released/" + modelData
                readonly property var lock: Planck.getProperty("/Feature/SKU/" + value).translator
                text: modelData
                textColor: Planck.getProperty(path + "/Flag").translator.state
                    ? Style.systemGreen01Color
                    : Style.systemRed01Color
                value: Planck.getProperty(path + "/SKU").translator
                    ? Planck.getProperty(path + "/SKU").translator.string
                    : ""
                textItem.color: !lock
                    ? Style.font01Color
                    : lock.state
                      ? Style.systemRed01Color
                      : Style.systemGreen01Color
            }
        }
    ]
}
