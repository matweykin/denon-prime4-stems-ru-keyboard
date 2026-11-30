import QtQuick 2.12
import QtQuick.Layouts 1.12

// Sliders for gain on high, medium, and low EQ bands.
PrefsConditionalEntry {
    id: micEq

    property string path
    property string label

    sourceComponent: Section {
        label: micEq.label
        Repeater {
            model: [
                {
                    title: (Math.scI18n ? Math.scI18n.t("Высокие частоты") : "Высокие частоты"),
                    path: `/Client/Preferences/${micEq.path}EqHighGain`,
                },
                {
                    title: (Math.scI18n ? Math.scI18n.t("Средние частоты") : "Средние частоты"),
                    path: `/Client/Preferences/${micEq.path}EqMidGain`,
                },
                {
                    title: (Math.scI18n ? Math.scI18n.t("Низкие частоты") : "Низкие частоты"),
                    path: `/Client/Preferences/${micEq.path}EqLowGain`,
                },
            ]

            PrefsSliderEntry {
                text: modelData.title
                prop: Planck.getProperty(`${modelData.path}`)
            }
        }
    }
}
