import QtQuick 2.12
import "Base"

EqSection {
    active: Config.audio.hasInputEqualizer &&
        (Config.audio.mic.hasMic2 || Config.audio.mic.hasAuxMic2) &&
        !Config.device.hasHardwareMicEqControl
    label: (Math.scI18n ? Math.scI18n.t("Эквалайзер Mic 2") : "Эквалайзер Mic 2")
    path: "Mic2"
}
