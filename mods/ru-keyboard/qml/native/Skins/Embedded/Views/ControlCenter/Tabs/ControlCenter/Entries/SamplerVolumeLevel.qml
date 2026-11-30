import QtQuick 2.12
import EngineOS.UI.Style 1.0
import "Base"

CCConditionalEntry {
    active: Config.audio.hasSampler && Config.ui.hasSamplerVolume
    sourceComponent: QObjPropertySliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Громкость сэмплера") : "Громкость сэмплера")
        prop: Planck.getProperty("/Engine/Sampler/VolumeLevel")
        leftHintComponent: Item {}
        rightHintComponent: Item {}
    }
}
