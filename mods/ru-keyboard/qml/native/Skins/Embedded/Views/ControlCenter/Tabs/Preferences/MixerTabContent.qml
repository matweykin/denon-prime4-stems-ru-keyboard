import QtQuick 2.12
import "Entries"
import "Entries/Base" as EntryBase
import Planck 1.0
import "Base"

FlickableTabContent {
    content: [
        SamplerOutput {},
        PlaylistCrossfadeTime {},
        MasterLimiter {},
        VUMeterMode {},
        EqType {},
        IsoEqHighXover {},
        IsoEqLowXover {},
        HeadphoneGain {},
        SmartHeadphoneCue {},
        CueSoloMode {},
        SplitCueOutput {},
        SumToMono {},
        OutputEQ {},
        EntryBase.SwitchEntry {
            text: (Math.scI18n ? Math.scI18n.t("Реверс кроссфейдера") : "Реверс кроссфейдера")
            readonly property var reverse: root.scCrossfaderReverse
            readonly property var position: root.scCrossfaderPosition
            visible: !!reverse && typeof reverse.state === "boolean"
                && !!position && typeof position.unnormalized === "number"
            enabled: root.scUiLoaded
            checkedExternally: visible && reverse.state
            onClicked: if (enabled && visible) {
                const on = !reverse.state
                if (root.scSetCrossfaderReverse(on))
                    root.scCall("crossfaderReverse=" + (on ? "1" : "0"))
            }
        },
        XFaderCutInLeft {},
        XFaderCutInRight {},
        EntryBase.ListEntry {
				text: (Math.scI18n ? Math.scI18n.t("Fader Echo") : "Fader Echo")
				visible: root.scHasMixer
				readonly property var vfx: PlanckGUI.views.transitionFx
				values: ["Off", "All Faders", "Upfader Only"]
				currentValue: vfx ? (!vfx.enabled ? "Off" : (vfx.triggerSource === 1 ? "Upfader Only" : "All Faders")) : (root.scUpfaderEcho ? "Upfader Only" : "Off")
				onSelected: function(index) {
					const on = index !== 0
					root.scUpfaderEcho = on
					root.scSetTransitionFx(vfx, on, index === 2)
					root.scCall("upfaderEcho=" + (on ? "1" : "0"))
				}
			},
			CrossfaderCalibration {}
    ]
}
