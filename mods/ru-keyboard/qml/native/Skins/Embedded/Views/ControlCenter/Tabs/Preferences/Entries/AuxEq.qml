import QtQuick 2.12
import "Base"

EqSection {
    active: Config.audio.hasInputEqualizer && (Config.audio.mic.hasAuxMic2 || Config.audio.hasBluetoothAuxSwitch)
    label: (Math.scI18n ? Math.scI18n.t("Эквалайзер AUX") : "Эквалайзер AUX")
    path: "Aux"
}
