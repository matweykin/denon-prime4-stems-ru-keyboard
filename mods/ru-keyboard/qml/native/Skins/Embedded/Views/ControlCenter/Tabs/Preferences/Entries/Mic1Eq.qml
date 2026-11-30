import QtQuick 2.12
import "Base"

EqSection {
    active: Config.audio.hasInputEqualizer && Config.audio.mic.hasMic1 && !Config.device.hasHardwareMicEqControl
    label: Config.audio.mic.hasMic2 || Config.audio.mic.hasAuxMic2 ? (Math.scI18n ? Math.scI18n.t("Эквалайзер Mic 1") : "Эквалайзер Mic 1") : (Math.scI18n ? Math.scI18n.t("Эквалайзер") : "Эквалайзер")
    path: "Mic1"
}
