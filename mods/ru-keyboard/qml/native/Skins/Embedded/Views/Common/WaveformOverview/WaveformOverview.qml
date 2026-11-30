import QtQuick.Layouts 1.15
import QtQuick 2.15
import Embedded as EngineXEmbedded
import Planck 1.0
import StateMap 1.0
import airQuick 1.0
import EngineOS.UI.Style 1.0

import EngineOS.UI.Style 1.0
import "../"
import "../../../Items"

Item {
    id: waveformOverview
    objectName: "Deck_WaveformOverview"

    property int deckIndex: 1

    readonly property bool isRemoteDeck: PlanckGUI.views.performanceViewController.deckController.isRemoteDeck[
            deckIndex - 1
        ] || false
    readonly property var deckView: PlanckGUI.views.performanceViewController.deckController.deckViews[deckIndex - 1]
    readonly property var deckData: deckView && deckView.deckData

    readonly property int trackLength: overview.trackData ? overview.trackData.lengthInSamples : 0

    readonly property QObjProperty pPlayPosition: Planck.getProperty(
        "/Engine/Deck%1/Track/PlayPosition".arg(waveformOverview.deckIndex)
    )
    readonly property real playPosition: songLoaded && pPlayPosition && pPlayPosition.translator
        ? pPlayPosition.translator.value
        : 0

    readonly property QObjProperty pSlipActive: Planck.getProperty(
        "/Engine/Deck%1/Track/SlipModeActive".arg(waveformOverview.deckIndex)
    )
    readonly property int scSlip: typeof root !== "undefined" && root && root.scShadowHeadOf ? root.scShadowHeadOf(deckIndex).slip || 0 : 0
    readonly property bool isSlipModeActive: scSlip > 0 || (!isRemoteDeck && pSlipActive && pSlipActive.translator
        ? pSlipActive.translator.value
        : false)

    readonly property QObjProperty pSlipModePosition: Planck.getProperty(
        "/Engine/Deck%1/Track/SlipModePosition".arg(waveformOverview.deckIndex)
    )
    readonly property int slipModePosition: scSlip > 0 ? scSlip : isSlipModeActive && pSlipModePosition && pSlipModePosition.translator
        ? pSlipModePosition.translator.unnormalized
        : 0
    readonly property real relativeSlipModePosition: isSlipModeActive && trackLength
        ? slipModePosition / trackLength
        : 0.0

    readonly property real songPosition: songLoaded ? deckData.songPosition : 0

    readonly property bool songLoaded: deckData?.songLoaded ?? false

    property bool isActiveDeck: false
    property bool needleDropEnabled: isActiveDeck || isRemoteDeck
    readonly property int availableHeight: timeBar.visible
        ? waveformOverview.height - timeBar.height
        : waveformOverview.height

    property int invisibleActiveAreaWidthAtBeginning: 0
    property int invisibleActiveAreaWidthAtEnd: 0

    property real markerScale: 1

    property bool timeBarOnlyOnActiveDeck: true

    property bool darkenInactiveDeck: false
    property int extraTouchHeight: 0
    property alias scrubMouseArea: mouseArea

    Item {
        id: waveformOverviewContainer
        objectName: "Deck_WaveformOverview_ViewContainer"
        anchors {
            fill: parent
            leftMargin: parent.invisibleActiveAreaWidthAtBeginning
            rightMargin: parent.invisibleActiveAreaWidthAtEnd
        }

        WaveformOverviewView {
            id: overview
            objectName: "Deck_WaveformOverview_WaveformOverviewView"
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                bottom: timeBar.visible
                    ? timeBar.top
                    : parent.bottom //timeBarOnlyOnActiveDeck && waveformOverview.isActiveDeck ? timeBar.top : parent.bottom
                bottomMargin: 7
            }

            visible: waveformOverview.songLoaded && !waveformOverview.isRemoteDeck
            trackData: {
                if (waveformOverview.isRemoteDeck) {
                    PlanckGUI.views.remoteHostScreenServicesController &&
                    PlanckGUI.views.remoteHostScreenServicesController.currentService
                        ? PlanckGUI.views.remoteHostScreenServicesController.currentService.getDeckController(
                              waveformOverview.deckIndex
                          ).trackData
                        : null
                } else if (waveformOverview.deckIndex == 1) {
                    Planck.trackDataDeck1
                } else if (waveformOverview.deckIndex == 2) {
                    Planck.trackDataDeck2
                } else if (waveformOverview.deckIndex == 3) {
                    Planck.trackDataDeck3
                } else if (waveformOverview.deckIndex == 4) {
                    Planck.trackDataDeck4
                } else {
                    null
                }
            }

            songPosition: slipNowLine.x / width

            remainingLowColor: rgbMode ? "#ff1428" : (root.scWave === "3band" ? "#0055e2" : Style.waveformLowColor)
            remainingMidColor: rgbMode ? "#00e632" : (root.scWave === "3band" ? "#ffa500" : Style.waveformMidColor)
            remainingHighColor: rgbMode ? "#0078ff" : (root.scWave === "3band" ? "#ffffff" : Style.waveformHighColor)
            elapsedLowColor: rgbMode ? "#7f0a14" : (root.scWave === "3band" ? "#00307f" : Style.waveformLowPastColor)
            elapsedMidColor: rgbMode ? "#007319" : (root.scWave === "3band" ? "#996300" : Style.waveformMidPastColor)
            elapsedHighColor: rgbMode ? "#003c80" : (root.scWave === "3band" ? "#999999" : Style.waveformHighPastColor)

            property QObjProperty waveformStyleProperty: Planck.getProperty(
                "/Client/Preferences/Profile/Application/WaveformStyle"
            )
            rgbMode: (waveformStyleProperty.translator && waveformStyleProperty.translator.index == 1) || isRemoteDeck

            displayType: Planck.getProperty("/Client/Preferences/Profile/Application/TrackOverviewStyle").translator
                .index === 1
                ? WaveformOverviewView.Butterfly
                : WaveformOverviewView.Praline
        }

        Image {
            anchors.fill: overview
            visible: waveformOverview.songLoaded && waveformOverview.isRemoteDeck
            source: waveformOverview.isRemoteDeck && overview.trackData ? overview.trackData.overviewWaveformUrlRGB : ""
        }

        Loader {
            anchors.fill: parent
            active: waveformOverview.darkenInactiveDeck && waveformOverview.songLoaded
            sourceComponent: Rectangle {
                color: Style.surface01Color
                opacity: waveformOverview.isActiveDeck ? 0 : 0.5
            }
        }

        TrackEndFlashWarning {
            deckIndex: waveformOverview.deckIndex
        }

        Rectangle {
            x: clippedLoopX
            width: clippedLoopWidth
            height: availableHeight
            visible: currentLoopStatus != 0 && waveformOverview.songLoaded

            color: Style.icon02Color
            opacity: loopEnableState ? 0.35 : 0.2

            readonly property bool clipping: proposedLoopX < overview.x
            readonly property int proposedLoopX: (loopInPosition / trackLength) * overview.width
            readonly property int proposedLoopWidth: ((loopOutPosition - loopInPosition) / trackLength) * overview.width
            readonly property int clippedLoopX: Math.max(overview.x, proposedLoopX)
            readonly property int clippedLoopWidth: clipping
                ? Math.max(0, proposedLoopWidth - Math.abs(overview.x - proposedLoopX))
                : proposedLoopWidth

            property real currentLoopInPosition: waveformOverview.deckData
                ? waveformOverview.deckData.loopRegions.currentLoopInPosition
                : -1
            property real currentLoopOutPosition: waveformOverview.deckData
                ? waveformOverview.deckData.loopRegions.currentLoopOutPosition
                : -1
            property bool loopEnableState: waveformOverview.deckData
                ? waveformOverview.deckData.loopRegions.loopEnableState
                : false
            property int currentLoopStatus: waveformOverview.deckData
                ? waveformOverview.deckData.loopRegions.currentLoopStatus
                : 0

            property double nowLinePositionInSamples: (nowLine.x / parent.width) * trackLength

            property double loopInPosition: currentLoopStatus & 0x01 ? currentLoopInPosition : nowLinePositionInSamples
            property double loopOutPosition: currentLoopStatus & 0x02
                ? currentLoopOutPosition
                : nowLinePositionInSamples
        }

        Repeater {
            model: 8

            WaveformOverviewLoop {
                x: (loopIn / trackLength) * parent.width
                width: ((loopRegionOutPosition - loopIn) / trackLength) * parent.width
                height: availableHeight
                opacity: 0.5
                zebra: activeOnLoad

                loopIndex: index

                property var loopRegion: waveformOverview.deckData &&
                    waveformOverview.deckData.loopRegions.getLoopRegion(index + 1)
                visible: loopRegion ? loopRegion.filled : false
                property double loopIn: loopRegion ? loopRegion.inPosition : -1
                property double loopRegionOutPosition: loopRegion ? loopRegion.outPosition : -1
                loopColor: loopRegion ? loopRegion.color : "red"
                property bool activeOnLoad: loopRegion ? loopRegion.activeOnLoad : false
                loopInPosition: loopIn
                loopOutPosition: loopRegionOutPosition
            }
        }

        WaveformOverviewCueMarker {
            x: (cuePosition / trackLength) * parent.width - width / 2.0
            height: availableHeight
            visible: overview.trackData && waveformOverview.songLoaded
            markerColor: Style.icon02Color
            triangleScale: waveformOverview.markerScale

            property int cuePosition: waveformOverview.deckData ? waveformOverview.deckData.tempCuePosition : 0
        }

        Repeater {
            model: 8

            WaveformOverviewQuickCueMarker {
                objectName: "Deck_WaveformOverview_QuickCueMarker"
                x: (quickCuePosition / trackLength) * parent.width - width / 2.0
                height: availableHeight

                property int cueIndex: index + 1
                property var quickCue: waveformOverview.deckData && waveformOverview.deckData.getQuickCue(cueIndex)
                visible: quickCue ? quickCue.exists : false
                property real quickCuePosition: quickCue ? quickCue.position : 0
                markerColor: quickCue ? quickCue.color : "red"

                triangleScale: waveformOverview.markerScale
            }
        }

        Rectangle {
            id: nowLine
            objectName: "Deck_WaveformOverview_NowLine"

            readonly property QObjProperty pColor: Planck.getProperty(
                "/Engine/Deck%1/Color".arg(waveformOverview.deckIndex)
            )
            readonly property color deckColor: pColor.translator ? pColor.translator.color : "transparent"

            property double position: isSlipModeActive ? relativeSlipModePosition : waveformOverview.songPosition
            x: Math.max(0, Math.min(position * parent.width - 2, parent.width - width))
            width: 4
            height: parent.height
            color: waveformOverview.isSlipModeActive ? Style.active01Color : Style.icon02Color
            visible: waveformOverview.songLoaded
        }

        Rectangle {
            id: slipNowLine
            objectName: "Deck_WaveformOverview_SlipLine"
            x: Math.max(0, Math.min(playPosition * parent.width - 2, parent.width - width))
            width: 4
            height: parent.height
            color: Style.icon02Color
            visible: waveformOverview.songLoaded && waveformOverview.isSlipModeActive
        }

        Timer {
            id: speedTimer
            onTriggered: minuteMarkersRepeater.speed = minuteMarkersRepeater.staticTime
                ? 1.0
                : (minuteMarkersRepeater.speedValue + 100.0) / 100.0
            interval: 100
        }

        Repeater {
            id: minuteMarkersRepeater
            model: minuteMarkersCount

            readonly property QObjProperty pTimeDisplayMode: Planck.getProperty(
                "/Client/Preferences/Profile/Application/TimeDisplayMode"
            )
            readonly property bool staticTime: pTimeDisplayMode && pTimeDisplayMode.translator
                ? pTimeDisplayMode.translator.state
                : false

            readonly property real speedValue: waveformOverview.deckData && !staticTime
                ? (waveformOverview.deckData.speedState + 100.0) / 100.0
                : 1.0
            onSpeedValueChanged: speedTimer.start()
            property real speed: 1.0

            readonly property bool speedIsZero: speed === 0.0

            readonly property QObjProperty pSampleRate: Planck.getProperty(
                "/Engine/Deck%1/Track/SampleRate".arg(waveformOverview.deckIndex)
            )
            readonly property double sampleRate: pSampleRate && pSampleRate.translator
                ? pSampleRate.translator.value
                : 44100.0
            readonly property int samplesPerMinute: sampleRate * 60

            readonly property real minutes: Math.ceil(waveformOverview.trackLength / (samplesPerMinute * speed))
            readonly property bool tenMinutesMarkers: minutes > 50
            readonly property real markersCount: speedIsZero ? 0 : tenMinutesMarkers ? Math.ceil(minutes / 10) : minutes
            readonly property real minuteMarkersCount: markersCount > parent.width / 4 ? 0 : markersCount
            readonly property real minuteLength: samplesPerMinute * speed

            Rectangle {
                id: minuteMarker
                objectName: `MinuteMarker_${index}`
                width: 2
                height: 6
                anchors.bottom: timeBar.visible ? timeBar.top : waveformOverviewContainer.bottom
                anchors.bottomMargin: 1
                readonly property int markerIndex: index

                readonly property real position: (minuteMarkersRepeater.minuteLength *
                        index *
                        (minuteMarkersRepeater.tenMinutesMarkers ? 10 : 1)) /
                    waveformOverview.trackLength
                x: Math.max(
                    0,
                    Math.min(
                        position * waveformOverviewContainer.width - width,
                        waveformOverviewContainer.width - width
                    )
                )

                visible: waveformOverview.songLoaded
                color: minuteMarkersRepeater.tenMinutesMarkers ? Style.active01Color : Style.icon02Color
            }
        }

        Rectangle {
            id: timeBar
            objectName: "Deck_WaveformOverview_TimeBar"
            height: 2
            anchors {
                bottom: waveformOverviewContainer.bottom
                left: showElapsed ? parent.left : nowLine.right
                right: showElapsed ? nowLine.left : parent.right
                leftMargin: showElapsed ? 0 : 1
                rightMargin: showElapsed ? 1 : 0
            }
            visible: waveformOverview.songLoaded &&
                ((waveformOverview.timeBarOnlyOnActiveDeck && waveformOverview.isActiveDeck) ||
                    !waveformOverview.timeBarOnlyOnActiveDeck)
            color: Style.icon02Color

            readonly property QObjProperty pTimeViewMode: Planck.getProperty("/Engine/Deck1/Track/TimeViewMode")
            readonly property bool showElapsed: pTimeViewMode && pTimeViewMode.translator
                ? pTimeViewMode.translator.state
                : false
        }
    }

    MouseArea {
        id: mouseArea
        anchors.centerIn: parent
        height: parent.height + extraTouchHeight
        width: parent.width

        readonly property QObjProperty pSetSongPosition: Planck.getProperty(
            "/Engine/Deck%1/Track/SetSongPosition".arg(waveformOverview.deckIndex)
        )

        readonly property QObjProperty pShowBrowseView: Planck.getProperty("/GUI/ShowBrowseView")
        readonly property bool playerViewVisible: pShowBrowseView.translator
            ? pShowBrowseView.translator.state === false
            : true

        preventStealing: true
        enabled: waveformOverview.needleDropEnabled &&
            (pSetSongPosition.translator || waveformOverview.isRemoteDeck) &&
            (Config.device.hasSideScreens || playerViewVisible)
        onPressed: mouse => {
            forceActiveFocus()
            setSongPositionFromMouseEvent(mouse)
        }
        onPositionChanged: mouse => {
            setSongPositionFromMouseEvent(mouse)
        }

        function setSongPositionFromMouseEvent(mouse) {
            if (mouse.x <= waveformOverview.invisibleActiveAreaWidthAtBeginning) {
                positionUpdater.setSongPositionNow(0)
            } else if (mouse.x - waveformOverview.invisibleActiveAreaWidthAtBeginning >=
                waveformOverviewContainer.width) {
                positionUpdater.setSongPositionNow(1)
            } else {
                positionUpdater.queueChange(
                    (mouse.x - waveformOverview.invisibleActiveAreaWidthAtBeginning) / waveformOverviewContainer.width
                )
            }
        }

        Timer {
            id: positionUpdater
            interval: Config.audio.deck.inputUpdateLimitInterval
            onTriggered: {
                if (waveformOverview.songPosition === position) {
                    return
                }
                setSongPositionNow(position)
            }

            property real position

            function setSongPositionNow(position) {
                if (waveformOverview.isRemoteDeck) {
                    if (PlanckGUI.views.remoteHostScreenServicesController.currentService)
                        PlanckGUI.views.remoteHostScreenServicesController.currentService
                            .getDeckController(waveformOverview.deckIndex)
                            .needleDrop(position)
                } else parent.pSetSongPosition.translator.value = position
            }

            function queueChange(newPosition) {
                position = newPosition
                start()
            }
        }
    }

    Rectangle {
        id: scDisplay
        objectName: "EngineX_Shadow_overview"
        readonly property Item owner: waveformOverview
        parent: layoutParent()
        function layoutParent() {
            let p = owner.parent
            while (p && (p instanceof RowLayout || p instanceof ColumnLayout || p instanceof GridLayout || p instanceof StackLayout || p instanceof Row || p instanceof Column || p instanceof Grid || p instanceof Flow)) p = p.parent
            return p
        }
        property bool scReady: false
        readonly property int deck: scReady && typeof root !== "undefined" && root && root.scShadowDeckFor ? root.scShadowDeckFor(owner) : 0
        readonly property bool active: typeof root !== "undefined" && root && root.scShadowVisible && root.scShadowVisible(deck)
        readonly property bool wave: "overview" === "waveform"
        readonly property bool overview: "overview" === "overview"
        readonly property bool performance: "overview" === "performance"
        readonly property bool graphical: wave || overview
        // Only a displayed layer follows the shadow state. Stock views keep hidden
        // instances of every lane (16-18 waveforms per player); each one used to
        // re-run its whole binding tree on every poll reply (16-20 ms GUI time).
        readonly property bool live: active && inheritedVisible
        readonly property var sample: live ? root.scShadowData(deck) : null
        // var properties notify on every write, even with the same object: copy
        // meta/cues/loops/grid/cueInfo only when the object itself changes.
        property var meta: null
        property var cues: root.scShadowEmptyArray
        property var loops: root.scShadowEmptyArray
        property real position: 0
        property bool stale: false
        property var cueInfo: null
        property var grid: root.scShadowEmptyArray
        property int gridSlots: 0 // grows in powers of two while shown; hidden layers keep none
        property int tileLo: 0
        property int tileHi: 31
        onLiveChanged: if (!live) gridSlots = 0
        property real gridAnchor: -Infinity
        function refreshSample() {
            const s = sample, m = s && s.meta || null
            if (m !== meta) meta = m
            const c = graphical && s ? root.scShadowCuesFor(deck, s) : root.scShadowEmptyArray
            if (c !== cues) cues = c
            refreshPosition()
            refreshDetails() // track/performance: cueInfo follows a jump or a cue edit at once
        }
        // The waveform scrolls on the render thread: an XAnimator, no per-frame property
        // writes or bindings on the GUI thread. The overview moves < 4 px/s and follows
        // the 200 ms clock without animation.
        // An Animator's clock counts frames at the display mode's whole refresh rate: 59
        // for the players' 59.34 Hz panel, so it runs 0.57 % fast (5.7 ms a second, 3.4 s
        // in ten minutes) and loses every dropped frame. The 200 ms clock steers it:
        // stop() writes the frame on screen back to x, the next run goes on from there
        // and closes what it is off the line within 0.4 s. Only a jump jumps.
        property real scrollSpeed: 0 // of the running scroll, track ms per animation ms
        property string scrollKey: ""
        property int scrollJumps: 0
        function contentX(ms) { return -(ms - span * playhead) / span * width }
        // Read from meta itself in the refresh functions: inside onMetaChanged the
        // bindings below (duration, totalPixels, ...) still hold the previous meta,
        // so a pending -> detail switch while paused drew the tile window of the
        // overview-only reply (no tile under the playhead: blank waveform).
        function metaDuration(m) { return m && m.durationMs > 0 ? m.durationMs : 1 }
        function metaWaveDuration(m) { return m && m.waveformDurationMs > 0 ? m.waveformDurationMs : metaDuration(m) }
        function metaTotalPixels(m) { return m && m.waveformWidth > 0 && m.waveformWidth <= 65536 ? m.waveformWidth : 0 }
        function metaTilePixels(m) { return m && m.tileWidth > 0 ? Math.min(2048, m.tileWidth) : 2048 }
        function refreshPosition(tick) {
            const now = Date.now(), s = sample
            const pos = s ? root.scShadowPosition(s, now) : 0
            if (pos !== position) position = pos
            const st = !!s && (s.stale || now - Math.max(s.at, root.scShadowLive.seen) >= root.scShadowExpiryMs)
            if (st !== stale) stale = st
            if (!wave) return
            const end = metaDuration(meta)
            const speed = live && visible && s && s.playing && !s.scratch && !st && pos < end ? root.scShadowRate(s) : 0
            if (speed > 0) {
                let from = pos, v = speed
                if (scroll.running && scrollSpeed > 0 && s.key === scrollKey && s.jumps === scrollJumps) {
                    if (!tick) return // a new sample on the same line: the clock steers there
                    scroll.stop()
                    const shown = (playhead - scMoving.x / width) * span
                    // Same track, no jump (seek, hot cue, loop) and within 300 ms: on from
                    // what is shown, at the speed that is on the line 0.4 s later.
                    if (Math.abs(pos - shown) <= 300) {
                        from = shown
                        v = Math.max(speed / 4, speed + (pos - shown) / 400)
                    }
                } else scroll.stop()
                from += v * 17 // a run shows its first value one frame after the last one's
                scrollSpeed = v; scrollKey = s.key; scrollJumps = s.jumps
                scroll.from = contentX(from)
                scroll.to = contentX(end)
                scroll.duration = Math.max(1, Math.round((end - from) / v))
                scroll.start()
            } else {
                const x = contentX(pos)
                if (s && s.scratch) {
                    if (scroll.running) scroll.stop()
                    if (scMoving.x !== x) scMoving.x = x
                } else if (scrollSpeed > 0 || scroll.running) {
                    // A stopped Animator has written its own value back: settle with a
                    // 1 ms run to x, so the scene ends at x too (CUE released on its spot).
                    scroll.stop()
                    scroll.from = x; scroll.to = x; scroll.duration = 1
                    scroll.start()
                } else if (scMoving.x !== x) scMoving.x = x
                scrollSpeed = 0
            }
        }
        // Forget the running line (zoom, size, visibility); refreshPosition restarts or settles.
        function restartScroll() { scrollSpeed = 0; refreshPosition() }
        function refreshDetails() {
            if (!graphical) {
                const ci = live ? root.scNextCueInfo(deck, 0) : null
                if (ci !== cueInfo) cueInfo = ci
            }
            if (!wave || !meta) {
                if (grid.length) grid = root.scShadowEmptyArray
                gridAnchor = -Infinity
                return
            }
            const padding = Math.min(span / 2, 10000), from = position - span * playhead, m = meta
            // Re-anchor at half the padding: the view (scrolled on the render thread)
            // runs up to one 200 ms clock ahead of start.
            if (Math.abs(from - gridAnchor) > padding / 2) {
                gridAnchor = from
                // Only the tiles under this window are drawn: every Image is its own
                // texture batch, and clipped ones still cost the render thread.
                const total = metaTotalPixels(m), tileMs = total > 0 ? metaTilePixels(m) / total * metaWaveDuration(m) : 0
                const lo = tileMs > 0 ? Math.floor((from - padding) / tileMs) : 0, hi = tileMs > 0 ? Math.floor((from + span + padding) / tileMs) : 31
                if (lo !== tileLo) tileLo = lo
                if (hi !== tileHi) tileHi = hi
                const rows = root.scShadowGrid(deck, m, from - padding, from + span + padding)
                if (rows.length > gridSlots) gridSlots = Math.max(32, 1 << Math.ceil(Math.log2(rows.length)))
                if (rows !== grid) grid = rows
            }
        }
        onSampleChanged: refreshSample()
        onVisibleChanged: { restartScroll(); if (visible) refreshDetails() }
        onWidthChanged: restartScroll()
        onMetaChanged: {
            const l = graphical && meta && meta.loops || root.scShadowEmptyArray
            if (l !== loops) loops = l
            gridAnchor = -Infinity; restartScroll(); refreshDetails()
        }
        onSpanChanged: { gridAnchor = -Infinity; restartScroll(); refreshDetails() }
        // The stale cut-off and the grid window still need a clock between replies.
        // A resting or stale sample does not move: its refreshes come with the sample.
        Timer { interval: 200; repeat: true; running: scDisplay.live && scDisplay.visible && scDisplay.sample !== null && scDisplay.sample.playing && !scDisplay.sample.stale; onTriggered: { scDisplay.refreshPosition(true); scDisplay.refreshDetails() } }
        readonly property real duration: metaDuration(meta)
        readonly property real waveformDuration: metaWaveDuration(meta)
        readonly property real pitchRate: wave && sample ? Math.max(0.05, 1 + (Number(sample.pitch) || 0) / 100) : 1
        readonly property real span: overview ? duration : Math.max(1000, (root.scZoomProp && root.scZoomProp.translator ? root.scZoomProp.translator.unnormalized : 8) * 1000) * pitchRate
        // The lane keeps the stock playhead setting (WaveFormItem.zeroPosition, fed
        // from /Client/Preferences/PlayheadPosition): same line as the local lanes.
        readonly property real playhead: "overview" === "overview" ? position / duration : wave && owner.zeroPosition > 0 && owner.zeroPosition < 1 ? owner.zeroPosition : 0.5
        onPlayheadChanged: if (wave) { gridAnchor = -Infinity; restartScroll(); refreshDetails() }
        // Stock overview style: Praline (default) grows from the bottom edge, Butterfly (1) is mirrored.
        readonly property bool half: "overview" === "overview" && (root.scTr("/Client/Preferences/Profile/Application/TrackOverviewStyle") || {}).index !== 1
        readonly property real start: overview ? 0 : position - span * playhead
        readonly property var tiles: meta && meta.detail && Array.isArray(meta.waveformTiles) ? meta.waveformTiles : []
        readonly property int totalPixels: metaTotalPixels(meta)
        readonly property int tilePixels: metaTilePixels(meta)
        readonly property bool tiled: wave && totalPixels > 0 && tiles.length > 0 && tiles.length <= 32
        readonly property bool detailed: !!meta && !!meta.detail && (!!meta.waveformUrl || tiled)
        readonly property int busyState: live && wave ? root.scShadowBusy(sample, meta, detailed) : 0
        // While the detail is still coming, the scrolling lane shows only grid + playhead; a stretched overview there looks like the whole song (user report 11-10).
        readonly property string imageUrl: !meta ? "" : (overview ? meta.overviewUrl || meta.waveformUrl : detailed ? meta.waveformUrl || meta.overviewUrl : meta.detailPending ? "" : meta.overviewUrl || meta.waveformUrl) || ""
        readonly property bool rgb: graphical && (wave && typeof owner.waveformStyleProperty !== "undefined" && owner.waveformStyleProperty.translator ? owner.waveformStyleProperty.translator.index === 1 : root.scWave === "rgb")
        readonly property color lowColor: (rgb ? "#ff1428" : (root.scWave === "3band" ? "#0055e2" : Style.waveformLowColor))
        readonly property color pastLowColor: (root.scWave === "3band" ? "#00307f" : Style.waveformLowPastColor)
        readonly property color midColor: (rgb ? "#00e632" : (root.scWave === "3band" ? "#ffa500" : Style.waveformMidColor))
        readonly property color pastMidColor: (root.scWave === "3band" ? "#996300" : Style.waveformMidPastColor)
        readonly property color highColor: (rgb ? "#0078ff" : (root.scWave === "3band" ? "#ffffff" : Style.waveformHighColor))
        readonly property color pastHighColor: (root.scWave === "3band" ? "#999999" : Style.waveformHighPastColor)
        readonly property real saturation: 1.612
        readonly property real brightAmp: 0.473
        readonly property real brightGain: 2.405
        readonly property real brightFloor: 0.197
        property string paletteQuery: ""
        property string pastPaletteQuery: ""
        function refreshPalette() {
            const suffix = "&saturation=" + saturation + "&brightAmp=" + brightAmp + "&brightGain=" + brightGain + "&brightFloor=" + brightFloor + (half ? "&half=1" : "")
            paletteQuery = "rgb=" + (rgb ? "1" : "0") + "&low=" + String(lowColor).slice(1) + "&mid=" + String(midColor).slice(1) + "&high=" + String(highColor).slice(1) + suffix
            pastPaletteQuery = rgb ? paletteQuery + "&dim=0.6" : "rgb=0&low=" + String(pastLowColor).slice(1) + "&mid=" + String(pastMidColor).slice(1) + "&high=" + String(pastHighColor).slice(1) + suffix
        }
        onRgbChanged: paletteUpdate.restart()
        onHalfChanged: paletteUpdate.restart()
        onLowColorChanged: paletteUpdate.restart()
        onMidColorChanged: paletteUpdate.restart()
        onHighColorChanged: paletteUpdate.restart()
        onPastLowColorChanged: paletteUpdate.restart()
        onPastMidColorChanged: paletteUpdate.restart()
        onPastHighColorChanged: paletteUpdate.restart()
        onSaturationChanged: paletteUpdate.restart()
        onBrightAmpChanged: paletteUpdate.restart()
        onBrightGainChanged: paletteUpdate.restart()
        onBrightFloorChanged: paletteUpdate.restart()
        // Coalesce the stock properties: never request intermediate mixed palettes.
        Timer { id: paletteUpdate; interval: 16; onTriggered: scDisplay.refreshPalette() }
        function waveAsset(url, past) { const query = past ? pastPaletteQuery : paletteQuery; return url && query ? root.scShadowAsset(url) + (url.indexOf("?") < 0 ? "?" : "&") + query : "" }
        function screenX(ms) { return ms / span * width }
        width: owner.width
        height: owner.height
        // Follow geometry signals, not the animation tick. Reparented layers must
        // also respect the visibility of every original ancestor.
        property bool inheritedVisible: false
        property var geometryWatches: []
        property var basis: Qt.matrix4x4(1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1)
        property real ax: NaN
        property real ay: NaN
        property real bx: NaN
        property real by: NaN
        property real cx: NaN
        property real cy: NaN
        function refreshGeometry() {
            let shown = active
            for (let p = owner; p && p !== parent; p = p.parent) if (!p.visible) { shown = false; break }
            inheritedVisible = shown
            if (!shown || !(owner.width > 0 && owner.height > 0)) return
            const a = owner.mapToItem(parent,0,0), b = owner.mapToItem(parent,1,0), c = owner.mapToItem(parent,0,1)
            if (ax === a.x && ay === a.y && bx === b.x && by === b.y && cx === c.x && cy === c.y) return
            ax=a.x; ay=a.y; bx=b.x; by=b.y; cx=c.x; cy=c.y
            basis = Qt.matrix4x4(b.x-a.x,c.x-a.x,0,a.x, b.y-a.y,c.y-a.y,0,a.y, 0,0,1,0, 0,0,0,1)
        }
        function unwatchGeometry() {
            for (let i=0;i<geometryWatches.length;i++) {
                const w=geometryWatches[i]
                try { w.signal.disconnect(w.callback) } catch(err) {}
            }
            geometryWatches=[]
        }
        function watchGeometry() {
            unwatchGeometry()
            for (let p=owner;p && p!==parent;p=p.parent) {
                for (const name of ["xChanged","yChanged","widthChanged","heightChanged","rotationChanged","scaleChanged","visibleChanged","parentChanged"]) {
                    const signal=p[name], callback=name === "parentChanged" ? watchGeometry : refreshGeometry
                    if (signal && signal.connect) {
                        signal.connect(callback)
                        geometryWatches.push({signal:signal,callback:callback})
                    }
                }
            }
            refreshGeometry()
        }
        onActiveChanged: refreshGeometry()
        onParentChanged: if (geometryWatches) watchGeometry()
        Component.onCompleted: { scReady = true; watchGeometry(); paletteUpdate.restart() }
        Component.onDestruction: unwatchGeometry()
        transform: Matrix4x4 { matrix: scDisplay.basis }
        z: {
            let p = owner
            while (p.parent && p.parent !== parent) p = p.parent
            return p.z + 0.01
        }
        clip: true
        visible: active && inheritedVisible && owner.width > 0 && owner.height > 0
        color: wave ? "black" : "#101114" // the stock lanes are black: on grey the stock fade over the left edge shows as a band
        Binding { target: scDisplay; property: "color"; value: scDisplay.overview ? Style.surface01Color : "transparent"; when: !scDisplay.wave; restoreMode: Binding.RestoreBindingOrValue }
        // Stock roots can hide an empty Engine slot. Restore their original bindings on exit;
        // never a value: read while the view was off screen, visible is false, and writing
        // that back hid the stock lane for good (Engine mode showed no waveform).
        Binding { target: scDisplay.owner; property: "visible"; value: true; when: scDisplay.active; restoreMode: Binding.RestoreBinding }
        Binding { target: scDisplay.owner; property: "enabled"; value: false; when: scDisplay.active; restoreMode: Binding.RestoreBindingOrValue }
        // The stock view under this one is fully covered: opacity 0 keeps its layout
        // but drops it from the scene graph (-2 % render thread at rest).
        Binding { target: scDisplay.owner; property: "opacity"; value: 0; when: scDisplay.visible; restoreMode: Binding.RestoreBindingOrValue }
        // Text lanes (track, performance) and the overview change a few times a
        // second at most: render them once into a texture (-3 % render thread at rest).
        layer.enabled: live && !wave
        Item {
            id: scMoving
            objectName: "EngineX_Shadow_Content"
            width: scDisplay.width; height: scDisplay.height
            // x: written by refreshPosition / XAnimator only (track coordinates inside).
            XAnimator { id: scroll; target: scMoving; easing.type: Easing.Linear }
            // Hidden stock lanes (most instances) build none of this: fewer objects and
            // bindings for every V4 collection to mark.
            Loader {
                active: scDisplay.live && scDisplay.graphical
                width: scDisplay.width; height: scDisplay.height
                sourceComponent: Component { Item {
        Image {
            visible: scDisplay.wave && source !== ""
            source: scDisplay.wave && !scDisplay.tiled && !(scDisplay.sample && scDisplay.sample.engine) ? scDisplay.waveAsset(scDisplay.imageUrl) : "" // a covered Engine slot has the overview only: not stretched over the scrolling lane
            sourceSize.width: scDisplay.overview || !scDisplay.detailed ? 1024 : 2048
            sourceSize.height: scDisplay.overview || !scDisplay.detailed ? 64 : 128
            asynchronous: true
            cache: false
            smooth: true
            fillMode: Image.Stretch
            x: scDisplay.screenX(0)
            y: 0
            width: (scDisplay.overview || !scDisplay.detailed ? scDisplay.duration : scDisplay.waveformDuration) / scDisplay.span * scDisplay.width
            height: scDisplay.height
            opacity: scDisplay.stale ? 0.55 : 1
            // Palette comes from the local stock waveform/theme, never the peer.
        }
        Repeater {
            model: scDisplay.tiled ? Math.min(32, scDisplay.tiles.length) : 0
            delegate: Image {
                required property int index
                readonly property int pixels: Math.max(0, Math.min(scDisplay.tilePixels, scDisplay.totalPixels - index * scDisplay.tilePixels))
                readonly property real startMs: index * scDisplay.tilePixels / scDisplay.totalPixels * scDisplay.waveformDuration
                readonly property real endMs: (index * scDisplay.tilePixels + pixels) / scDisplay.totalPixels * scDisplay.waveformDuration
                source: scDisplay.waveAsset(scDisplay.tiles[index])
                visible: index >= scDisplay.tileLo && index <= scDisplay.tileHi
                sourceSize.width: Math.min(2048, pixels)
                sourceSize.height: 128
                asynchronous: true; cache: false; smooth: true
                fillMode: Image.Stretch
                x: scDisplay.screenX(startMs)
                y: 0
                width: (endMs - startMs) / scDisplay.span * scDisplay.width
                height: scDisplay.height
                opacity: scDisplay.stale ? 0.55 : 1
            }
        }
        // Native overview: elapsed RGB is 60%; band mode uses the stock Past colors.
        // Clipped into non-overlapping left (past) and right (remaining) strips over the
        // 30 px height above timeBar, with the stock 2.2x / 1.3x bottom-anchored scale (6c0e5ac).
        Item {
            id: scOverviewStrip
            visible: scDisplay.overview
            clip: true
            width: scDisplay.width
            height: Math.max(2, scDisplay.height - 2)
            readonly property real splitX: Math.max(0, Math.min(scDisplay.width, scDisplay.playhead * scDisplay.width))
            readonly property real yStretch: scDisplay.half ? (scDisplay.rgb ? 1.3 : 2.2) : 1
            Item {
                width: scOverviewStrip.splitX
                height: scOverviewStrip.height
                clip: true
                Image {
                    source: scDisplay.overview ? scDisplay.waveAsset(scDisplay.imageUrl, true) : ""
                    sourceSize.width: 1024; sourceSize.height: 64
                    width: scDisplay.width; height: scOverviewStrip.height
                    asynchronous: true; cache: false; smooth: true
                    fillMode: Image.Stretch
                    opacity: scDisplay.stale ? 0.55 : 1
                    transform: Scale { origin.y: scOverviewStrip.height; yScale: scOverviewStrip.yStretch }
                }
            }
            Item {
                anchors.right: parent.right
                width: Math.max(0, scDisplay.width - scOverviewStrip.splitX)
                height: scOverviewStrip.height
                clip: true
                Image {
                    anchors.right: parent.right
                    source: scDisplay.overview ? scDisplay.waveAsset(scDisplay.imageUrl, false) : ""
                    sourceSize.width: 1024; sourceSize.height: 64
                    width: scDisplay.width; height: scOverviewStrip.height
                    asynchronous: true; cache: false; smooth: true
                    fillMode: Image.Stretch
                    opacity: scDisplay.stale ? 0.55 : 1
                    transform: Scale { origin.y: scOverviewStrip.height; yScale: scOverviewStrip.yStretch }
                }
            }
        }
        // A fixed pool of grid lines: a new grid window (every half span of play)
        // re-reads grid[index] instead of destroying and creating every delegate,
        // which was the main JS garbage of a playing shadow deck.
        Repeater {
            model: scDisplay.gridSlots
            // The stock grid: a short grey tick at both edges on every beat (underneath
            // the waveform, z: -1); a bar has red ticks, a line between them and its
            // outlined number at the bottom left (on top of the waveform, z: 1).
            delegate: Item {
                id: scBeat
                required property int index
                readonly property var beat: index < scDisplay.grid.length ? scDisplay.grid[index] : null
                readonly property bool bar: beat !== null && beat.number % 4 === 0
                visible: beat !== null
                z: bar ? 1 : -1
                x: beat ? scDisplay.screenX(beat.ms) - 2 : 0
                width: 4; height: scDisplay.height
                Rectangle { width: 4; height: 8; color: scBeat.bar ? Style.error01Color : Style.gridlinesColor }
                Rectangle { y: scBeat.height - 8; width: 4; height: 8; color: scBeat.bar ? Style.error01Color : Style.gridlinesColor }
                Rectangle { visible: scBeat.bar; x: 1; y: 8; width: 2; height: scBeat.height - 16; color: Style.icon01Color }
                Text { textFormat: Text.PlainText; visible: scBeat.bar; anchors.right: scBeat.left; anchors.rightMargin: 5; anchors.bottom: scBeat.bottom; anchors.bottomMargin: 3; text: scBeat.bar ? scBeat.beat.number / 4 + 1 : ""; color: Style.font02Color; style: Text.Outline; styleColor: Style.surface01Color; font.pixelSize: 15; font.weight: Font.Medium }
            }
        }
        Repeater {
            model: scDisplay.loops
            delegate: Rectangle {
                required property var modelData
                readonly property real clipLeft: scDisplay.screenX(modelData.startMs)
                readonly property real clipRight: scDisplay.screenX(modelData.endMs)
                visible: clipRight > clipLeft
                x: clipLeft; width: Math.max(0, clipRight - clipLeft); height: scDisplay.height
                color: modelData.c || "#26a6ff"
                opacity: 0.18
                Text { textFormat: Text.PlainText; text: modelData.n || ""; color: "white"; font.pixelSize: 10; elide: Text.ElideRight; width: parent.width }
            }
        }
        Repeater {
            model: scDisplay.cues
            delegate: Item {
                id: scCueItem
                required property var modelData
                readonly property bool isMainCue: modelData.i === 0
                readonly property color cueColor: isMainCue ? Style.icon02Color : (modelData.c || "#26a6ff")
                readonly property string cueLabel: isMainCue ? "" : (modelData.n || "")
                x: scDisplay.screenX(modelData.ms)
                width: 0
                height: scDisplay.overview ? Math.max(2, scDisplay.height - 2) : scDisplay.height
                z: 4
                EngineXEmbedded.ColoredImage {
                    id: scCueUpper
                    objectName: "HotCueTriangle"
                    visible: scDisplay.wave
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.left
                    source: scDisplay.wave ? Qt.resolvedUrl("./img/cue.png") : ""
                    color: scCueItem.cueColor
                }
                Text {
                    objectName: "HotCueLabel"
                    visible: scDisplay.wave && text.length > 0
                    anchors.right: scCueUpper.left
                    anchors.top: parent.top
                    textFormat: Text.PlainText
                    text: scCueItem.cueLabel
                    color: Style.font02Color
                    font.pixelSize: 17
                    Rectangle {
                        z: -1
                        anchors.fill: parent
                        color: Style.surface01Color
                    }
                }
                EngineXEmbedded.ColoredImage {
                    objectName: "HotCueTriangle"
                    visible: scDisplay.wave
                    rotation: 180
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.left
                    source: scDisplay.wave ? Qt.resolvedUrl("./img/cue.png") : ""
                    color: scCueItem.cueColor
                }
                Rectangle {
                    visible: scDisplay.overview
                    anchors.horizontalCenter: parent.left
                    anchors.horizontalCenterOffset: 0.5
                    width: 3
                    height: Math.max(0, parent.height - 2)
                    color: scCueItem.cueColor
                    antialiasing: true
                }
                EngineXEmbedded.ColoredImage {
                    visible: scDisplay.overview
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.left
                    source: scDisplay.overview ? Qt.resolvedUrl("./img/icon_cue.png") : ""
                    color: scCueItem.cueColor
                    scale: scDisplay.owner && scDisplay.owner.markerScale ? scDisplay.owner.markerScale : 0.75
                    transformOrigin: Item.Bottom
                }
            }
        }
                } }
            }
        } // scMoving: only this item moves each animation frame
        Loader {
            active: scDisplay.live && scDisplay.graphical
            anchors.fill: parent
            sourceComponent: Component { Item {
        // The stock overview's minute marks (every 10 minutes above 50).
        Repeater {
            id: scMinutes
            readonly property int step: scDisplay.duration > 3000000 ? 10 : 1
            readonly property int count: "overview" === "overview" && scDisplay.meta ? Math.ceil(scDisplay.duration / (60000 * step)) : 0
            model: count > scDisplay.width / 4 ? 0 : count
            delegate: Rectangle {
                required property int index
                x: Math.max(0, Math.min(index * 60000 * scMinutes.step / scDisplay.duration * scDisplay.width - width, scDisplay.width - width))
                y: scDisplay.height - height - 3
                width: 2; height: 6
                color: scMinutes.step > 1 ? Style.active01Color : Style.icon02Color
            }
        }
        Rectangle {
            objectName: "Deck_WaveformOverview_TimeBar"
            visible: scDisplay.overview && !!scDisplay.sample && !scDisplay.sample.engine
            readonly property var tv: typeof PlanckGUI !== "undefined" && PlanckGUI && PlanckGUI.views && PlanckGUI.views.timeInfoViewController && scDisplay.deck > 0 ? PlanckGUI.views.timeInfoViewController.timeInfoViews[scDisplay.deck - 1] : null
            readonly property bool showElapsed: !!(tv && tv.flipped)
            readonly property real nowX: Math.max(0, Math.min(scDisplay.playhead * scDisplay.width - 2, scDisplay.width - 4))
            x: showElapsed ? 0 : Math.min(scDisplay.width, nowX + 5)
            y: scDisplay.height - 2
            width: Math.max(0, showElapsed ? nowX - 1 : scDisplay.width - x)
            height: 2
            color: Style.icon02Color
        }
        // Stock TrackEndFlashWarning: red flash on the overview when remaining time <= TrackEndWarningTime.
        Rectangle {
            objectName: "EngineX_TrackEndWarning"
            visible: scDisplay.overview
            anchors.fill: parent
            readonly property var warnTr: scDisplay.overview ? root.scTr("/Client/Preferences/Profile/Application/TrackEndWarningTime") : null
            readonly property real warnSec: warnTr ? (parseInt(warnTr.string) || warnTr.unnormalized || 0) : 0
            readonly property real totalMs: (scDisplay.sample && scDisplay.sample.durationMs) || scDisplay.duration
            readonly property bool endWarning: scDisplay.overview && !!scDisplay.sample && scDisplay.sample.playing && !scDisplay.stale && totalMs > 0 && warnSec > 0 && totalMs - scDisplay.position > 0 && totalMs - scDisplay.position <= warnSec * 1000
            readonly property var flashTr: endWarning ? root.scTr("/Engine/Master/GlobalButtonFlashState") : null
            color: Style.systemRed01Color
            opacity: endWarning && flashTr && flashTr.state ? 0.7 : 0.0
            Behavior on opacity { OpacityAnimator { duration: 280 } }
        }
        Rectangle {
            visible: scDisplay.graphical && !!scDisplay.sample && !scDisplay.sample.engine // a track on its way has no position yet
            x: Math.max(0, Math.min(scDisplay.width - width, Math.round(scDisplay.playhead * scDisplay.width - width / 2)))
            width: scDisplay.wave ? 6 : 4; height: scDisplay.height; color: scDisplay.wave ? Style.surface01Color : Style.icon02Color
            Rectangle {
                visible: scDisplay.wave
                x: 1; width: 4; height: parent.height
                color: Style.icon02Color
            }
        }
        Text { textFormat: Text.PlainText;
            visible: !!scDisplay.sample
            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 2
            color: "#dddddd"; font.pixelSize: 10
            text: !scDisplay.sample ? "" : (scDisplay.stale ? (Math.scI18n ? Math.scI18n.t("НЕТ СВЯЗИ · ") : "НЕТ СВЯЗИ · ") : "") + (scDisplay.sample.metadataOnly ? (Math.scI18n ? Math.scI18n.t("УДАЛЁННО") : "УДАЛЁННО") : scDisplay.sample.engine || scDisplay.busyState > 0 ? "" : !scDisplay.meta ? (Math.scI18n ? Math.scI18n.t("Ожидание анализа накопителя") : "Ожидание анализа накопителя") : !scDisplay.detailed && !(scDisplay.meta.detailPending && !scDisplay.overview) ? (Math.scI18n ? Math.scI18n.t("ОБЗОР") : "ОБЗОР") : "")
        }
            } }
        }
        // Covers remote Stems, needle-drop, grid editing and transport touch targets;
        // only presses inside the shadow header's time display flip Elapsed/Remaining.
        MouseArea { objectName: "EngineX_ShadowBlocker"; anchors.fill: parent; acceptedButtons: Qt.AllButtons; preventStealing: true; function handlePress(x, y) { return !scDisplay.graphical && typeof scHeaderLoader !== "undefined" && scHeaderLoader.item ? scHeaderLoader.item.tryFlipTime(x, y) : false } onPressed: function(mouse) { handlePress(mouse.x, mouse.y) }; onWheel: function(wheel) { wheel.accepted = true } }
    }
}
