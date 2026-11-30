import QtQuick 2.12
import "../Entries"
import "../Base"
import "Entries"

FlickableTabContent {
    content: [
        UseLayoutProxyDeck {},
        MemoryGuards {},
        ComputerModeDecks {},
        CrashOptions {},
        CrashTheApp {},
        CorruptFSCrypt {},
        CrashOnFreeze {},
        FreezeTheMainThread {},
        SentryEvent {},
        EnableCoreDumpGeneration {},
        AudioDropoutEntry {},
        CrashOnAudioBufferUnderrun {},
        HaltMainThreadEntry {},
        SimulateStreamingHTTPErrors {},
        SimulateNetworkDisconnects {},
        SimulateSlowDownloads {},
        StreamingExpiredAccount {},
        SimulatePowerFailEntry {},
        ToggleRotation {},
        RestartNetwork {},
        ResetXRunCounter {},
        ResetAllocationsCounter {},
        DetectUILags {},
        FillPageCache {},
        ClearPageCache {},
        NetworkSpeedTest {},
        PlayLatencyTest {},
        PrefsHeadline {
            text: "Системные тесты"
        },
        StartSystemTests {},
        PrefsHeadline {
            text: (Math.scI18n ? Math.scI18n.t("Функции") : "Функции")
        },
        LockGuiTo30Fps {},
        RemoteStartStop {},
        EnableRecordAndPlayMidi {},
        RecordingFileLengthLimit {},
        RecordingGain {},
        SwapMainAndCueOutput {},
        SwapZoneAndCueOutput {},
        TouchFxParameterMeterEnabled {},
        TouchFxShowAllParams {},
        ReverbSweepEffect {},
        LeftDeckControllerConnected {},
        RightDeckControllerConnected {},
        ControllerConnected {},
        FakeAcEnable {},
        FakeAcCharging {},
        FakeAcBatteryPower {},
        RGBWaveformSaturation {},
        RGBWaveformBrightAmpFactor {},
        RGBWaveformBrightFloor {},
        RGBWaveformBrightGain {},
        PrefsHeadline {
            text: (Math.scI18n ? Math.scI18n.t("Профиль") : "Профиль")
        },
        ForceInvalidProfileToken {}
    ]
}
