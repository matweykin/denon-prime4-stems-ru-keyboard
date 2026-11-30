import QtQuick.Layouts 1.15
import QtQuick 2.15
import Embedded as EngineXEmbedded
import EngineOS.UI.Controls 1.0 as ScStock
import StateMap 1.0
import airQuick 1.0
import Planck 1.0
import EngineOS.UI.Style 1.0

WaveFormItem {
    id: waveformView

    property int deckIndex: 1

    zeroPosition: 0.5025

    readonly property bool isRemoteDeck: PlanckGUI.views.performanceViewController.deckController.isRemoteDeck[
            deckIndex - 1
        ] || false
    readonly property var deckView: PlanckGUI.views.performanceViewController.deckController.deckViews[deckIndex - 1]
    readonly property var deckData: deckView && deckView.deckData

    heightHighColor: isRemoteDeck
        ? Qt.rgba(0, 0, 1, 1)
        : rgbMode ? "#0078ff" : (root.scWave === "3band" ? "#f0f4ff" : Style.waveformHighFadeColor)
    heightMidColor: isRemoteDeck
        ? Qt.rgba(0, 1, 0, 1)
        : rgbMode ? "#00e632" : (root.scWave === "3band" ? "#b46a06" : Style.waveformMidFadeColor)
    heightLowColor: isRemoteDeck
        ? Qt.rgba(1, 0, 0, 1)
        : rgbMode ? "#ff1428" : (root.scWave === "3band" ? "#0055e2" : Style.waveformLowFadeColor)
    colorHighColor: (root.scWave === "3band" ? "#ffffff" : Style.waveformHighColor)
    colorMidColor: (root.scWave === "3band" ? "#ffa500" : Style.waveformMidColor)
    colorLowColor: (root.scWave === "3band" ? "#0055e2" : Style.waveformLowColor)

    saturationRgbWave: PlanckGUI.views.performanceViewController.waveformController.saturationRgbWave
    brightAmpFactorRgbWave: PlanckGUI.views.performanceViewController.waveformController.brightAmpFactorRgbWave
    brightFloorRgbWave: PlanckGUI.views.performanceViewController.waveformController.brightFloorRgbWave
    brightGainRgbWave: PlanckGUI.views.performanceViewController.waveformController.brightGainRgbWave

    verticalMargin: 23

    beatGridOffset: 8
    beatGridMarkerWidth: 6
    beatGridMarkerLineWidth: 3
    beatGridMarkerSmoothPower: 4
    beatColor: Style.gridlinesColor
    beatLineColor: Style.icon01Color
    downBeatColor: Style.icon01Color
    anchorColor: "transparent"
    beatGridVisible: deckData ? deckData.beatGridVisible : true

    property bool showCueAndLoopLabels: true
    property real loopInMarkerTextSize: 17
    property real cueMarkerTextSize: 17

    cuePosition: deckData ? deckData.tempCuePosition : 0

    property QObjProperty waveformStyleProperty: Planck.getProperty(
        "/Client/Preferences/Profile/Application/WaveformStyle"
    )
    rgbMode: (waveformStyleProperty.translator && waveformStyleProperty.translator.index == 1) || isRemoteDeck

    trackData: {
        if (isRemoteDeck) {
            PlanckGUI.views.remoteHostScreenServicesController &&
            PlanckGUI.views.remoteHostScreenServicesController.currentService
                ? PlanckGUI.views.remoteHostScreenServicesController.currentService.getDeckController(deckIndex)
                      .trackData
                : null
        } else if (deckIndex == 1) {
            Planck.trackDataDeck1
        } else if (deckIndex == 2) {
            Planck.trackDataDeck2
        } else if (deckIndex == 3) {
            Planck.trackDataDeck3
        } else if (deckIndex == 4) {
            Planck.trackDataDeck4
        } else {
            null
        }
    }

    CueMarker {
        objectName: "Deck_Waveform_CueMarker"
        parent: waveformView
        height: Math.floor(waveformView.height)
        samplePosition: waveformView.cuePosition
        exists: true
        name: ""
        color: Style.icon02Color
        textSize: waveformView.cueMarkerTextSize
        property int index: 0
    }

    Repeater {
        model: 8

        QuickCueMarker {
            objectName: "Deck_Waveform_QuickCueMarker"
            required property int index
            parent: waveformView
            height: Math.floor(waveformView.height)
            property var quickCue: waveformView.deckData && waveformView.deckData.getQuickCue(index + 1)
            samplePosition: quickCue ? quickCue.position : 0
            exists: quickCue ? quickCue.exists : false
            name: waveformView.showCueAndLoopLabels && quickCue ? quickCue.name : ""
            color: quickCue ? quickCue.color : "red"
            textSize: waveformView.cueMarkerTextSize
        }
    }

    property int numberOfStoredLoopsSameAsActiveLoop: 0

    property int nowLinePositionInSamples: positionItem ? positionItem.currentPosition : 0

    property real currentLoopInPosition: waveformView.deckData
        ? waveformView.deckData.loopRegions.currentLoopInPosition
        : -1
    property real currentLoopOutPosition: waveformView.deckData
        ? waveformView.deckData.loopRegions.currentLoopOutPosition
        : -1
    property int loopStatus: waveformView.deckData ? waveformView.deckData.loopRegions.currentLoopStatus : 0
    property int loopRegionCreationIndex: waveformView.deckData
        ? waveformView.deckData.loopRegions.loopRegionCreationIndex
        : -1

    Repeater {
        model: 8

        Loop {
            objectName: "Deck_Waveform_Loop"
            view: waveformView

            required property int index

            property var loopRegion: waveformView.deckData && waveformView.deckData.loopRegions.getLoopRegion(index + 1)

            property bool loopRegionFilled: loopRegion ? loopRegion.filled : false
            property real loopRegionInPosition: loopRegion ? loopRegion.inPosition : -1
            property real loopRegionOutPosition: loopRegion ? loopRegion.outPosition : -1

            activeColor: loopRegion ? loopRegion.color : "red"
            inactiveColor: activeColor

            text: waveformView.showCueAndLoopLabels && loopRegion ? loopRegion.name : ""

            property bool activeOnLoad: loopRegion ? loopRegion.activeOnLoad : false

            loopIn: {
                if (loopRegionFilled) {
                    loopRegionInPosition
                } else if (parent.loopRegionCreationIndex == index) {
                    if (parent.loopStatus & 0x01) {
                        parent.currentLoopInPosition
                    } else {
                        waveformView.nowLinePositionInSamples
                    }
                } else {
                    ;-1.0
                }
            }

            loopOut: {
                if (loopRegionFilled) {
                    loopRegionOutPosition
                } else if (parent.loopRegionCreationIndex == index) {
                    if (parent.loopStatus & 0x02) {
                        parent.currentLoopOutPosition
                    } else {
                        waveformView.nowLinePositionInSamples
                    }
                } else {
                    ;-1.0
                }
            }

            show: loopRegionFilled || loopRegionCreationIndex == index

            showLoopIn: loopRegionFilled || (loopRegionCreationIndex == index && waveformView.loopStatus & 0x01)
            showLoopOut: loopRegionFilled || (loopRegionCreationIndex == index && waveformView.loopStatus & 0x02)

            active: false
            minimized: true
            zebra: activeOnLoad

            property bool isSameAsActiveLoop: loopIn == activeLoop.loopIn &&
                loopOut == activeLoop.loopOut &&
                activeLoop.loopIn != activeLoop.loopOut
            onIsSameAsActiveLoopChanged: parent.numberOfStoredLoopsSameAsActiveLoop =
                parent.numberOfStoredLoopsSameAsActiveLoop + (isSameAsActiveLoop ? 1 : -1)

            bodyAlpha: 0.8

            inMarkerTextSize: waveformView.loopInMarkerTextSize
        }
    }

    Loop {
        id: activeLoop
        objectName: "Deck_Waveform_ActiveLoop"

        active: waveformView.deckData ? waveformView.deckData.loopRegions.loopEnableState : false

        view: waveformView
        show: waveformView.loopStatus != 0

        showLoopIn: waveformView.loopStatus & 0x01
        showLoopOut: waveformView.loopStatus & 0x02

        loopIn: {
            if (show) {
                showLoopIn ? parent.currentLoopInPosition : waveformView.nowLinePositionInSamples
            } else {
                0
            }
        }

        loopOut: {
            if (show) {
                showLoopOut ? parent.currentLoopOutPosition : waveformView.nowLinePositionInSamples
            } else {
                0
            }
        }

        minimized: false
        factor: parent.numberOfStoredLoopsSameAsActiveLoop ? 1 - labelHeightRatio : 1.0
        isTopmost: true
        activeColor: Style.loopActiveColor
        inactiveColor: Style.loopInactiveColor
        markerColor: Style.icon02Color

        bodyAlpha: active ? Style.loopActiveColor.a : Style.loopInactiveColor.a
        inMarkerTextSize: waveformView.loopInMarkerTextSize
    }

    LoopRoll {
        itemLayer: WaveFormSubItem.LoopRollScaled
        height: parent.height
    }

    Loop {
        id: sliceLoop
        view: waveformView

        activeColor: continuousMode ? Style.slicer01Color : Style.slicer02Color
        inactiveColor: Style.surface04Color

        property QObjProperty pActiveSliceIndex: Planck.getProperty(
            "/Engine/Deck%1/Track/Slicer/CurrentSliceIndex".arg(waveformView.deckIndex)
        )
        property int activeSliceIndex: pActiveSliceIndex && pActiveSliceIndex.translator
            ? pActiveSliceIndex.translator.unnormalized
            : -1

        property QObjProperty pSlicerLoopActive: zoomItem ? zoomItem.slicerLoopActiveProperty : null
        property bool slicerLoopActive: pSlicerLoopActive && pSlicerLoopActive.translator
            ? pSlicerLoopActive.translator.state
            : false

        readonly property QObjProperty pView: Planck.getProperty("/Engine/Deck%1/Pads/View".arg(waveformView.deckIndex))
        readonly property string padMode: pView && pView.translator ? pView.translator.string : ""
        readonly property bool continuousMode: padMode === "SLICER"

        show: activeSliceIndex != -1 && slicerLoopActive
        loopIn: activeSliceIndex != -1 ? waveformView.getSliceLoopIn(activeSliceIndex) : -1
        loopOut: activeSliceIndex != -1 ? waveformView.getSliceLoopOut(activeSliceIndex) : -1

        showLoopIn: false
        showLoopOut: false

        active: true
        minimized: false

        bodyAlpha: 0.8
        borderVisible: true

        inMarkerTextSize: waveformView.loopInMarkerTextSize
    }

    Rectangle {
        id: scDisplay
        objectName: "EngineX_Shadow_waveform"
        readonly property Item owner: waveformView
        parent: layoutParent()
        function layoutParent() {
            let p = owner.parent
            while (p && (p instanceof RowLayout || p instanceof ColumnLayout || p instanceof GridLayout || p instanceof StackLayout || p instanceof Row || p instanceof Column || p instanceof Grid || p instanceof Flow)) p = p.parent
            return p
        }
        property bool scReady: false
        readonly property int deck: scReady && typeof root !== "undefined" && root && root.scShadowDeckFor ? root.scShadowDeckFor(owner) : 0
        readonly property bool active: typeof root !== "undefined" && root && root.scShadowVisible && root.scShadowVisible(deck)
        readonly property bool wave: "waveform" === "waveform"
        readonly property bool overview: "waveform" === "overview"
        readonly property bool performance: "waveform" === "performance"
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
        readonly property real playhead: "waveform" === "overview" ? position / duration : wave && owner.zeroPosition > 0 && owner.zeroPosition < 1 ? owner.zeroPosition : 0.5
        onPlayheadChanged: if (wave) { gridAnchor = -Infinity; restartScroll(); refreshDetails() }
        // Stock overview style: Praline (default) grows from the bottom edge, Butterfly (1) is mirrored.
        readonly property bool half: "waveform" === "overview" && (root.scTr("/Client/Preferences/Profile/Application/TrackOverviewStyle") || {}).index !== 1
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
        readonly property color lowColor: (!rgb && typeof owner.colorLowColor !== "undefined" ? owner.colorLowColor : typeof owner.heightLowColor !== "undefined" ? owner.heightLowColor : (rgb ? "#ff1428" : (root.scWave === "3band" ? "#0055e2" : Style.waveformLowFadeColor)))
        readonly property color pastLowColor: (root.scWave === "3band" ? "#00307f" : Style.waveformLowPastColor)
        readonly property color midColor: (!rgb && typeof owner.colorMidColor !== "undefined" ? owner.colorMidColor : typeof owner.heightMidColor !== "undefined" ? owner.heightMidColor : (rgb ? "#00e632" : (root.scWave === "3band" ? "#b46a06" : Style.waveformMidFadeColor)))
        readonly property color pastMidColor: (root.scWave === "3band" ? "#996300" : Style.waveformMidPastColor)
        readonly property color highColor: (!rgb && typeof owner.colorHighColor !== "undefined" ? owner.colorHighColor : typeof owner.heightHighColor !== "undefined" ? owner.heightHighColor : (rgb ? "#0078ff" : (root.scWave === "3band" ? "#f0f4ff" : Style.waveformHighFadeColor)))
        readonly property color pastHighColor: (root.scWave === "3band" ? "#999999" : Style.waveformHighPastColor)
        readonly property real saturation: (typeof owner.saturationRgbWave !== "undefined" ? owner.saturationRgbWave : 1.612)
        readonly property real brightAmp: (typeof owner.brightAmpFactorRgbWave !== "undefined" ? owner.brightAmpFactorRgbWave : 0.473)
        readonly property real brightGain: (typeof owner.brightGainRgbWave !== "undefined" ? owner.brightGainRgbWave : 2.405)
        readonly property real brightFloor: (typeof owner.brightFloorRgbWave !== "undefined" ? owner.brightFloorRgbWave : 0.197)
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
            readonly property int count: "waveform" === "overview" && scDisplay.meta ? Math.ceil(scDisplay.duration / (60000 * step)) : 0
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
        Loader {
            id: scBusy
            // Auto mode, a CDJ this renderer draws because Engine cannot have its file
            // (sample.fallback, cdjFallback in stream-sync): the same line says why, for
            // 8 s per track, and for as long as the lane has no waveform to draw.
            readonly property string why: scDisplay.busyState === 0 && scDisplay.live && scDisplay.sample && !scDisplay.sample.stale && scDisplay.sample.fallback || ""
            readonly property string whyKey: why === "" ? "" : why + scDisplay.sample.key
            property string told: ""
            Timer { interval: 8000; running: scDisplay.visible && scBusy.whyKey !== "" && scBusy.whyKey !== scBusy.told; readonly property string key: scBusy.whyKey; onKeyChanged: if (running) restart(); onTriggered: scBusy.told = scBusy.whyKey }
            active: scDisplay.busyState > 0 || why !== "" && (told !== whyKey || scDisplay.sample.metadataOnly)
            // Beside the stock playhead line (drawn over the lane), on its wider side.
            readonly property real line: scDisplay.playhead * scDisplay.width
            readonly property real room: Math.max(line, scDisplay.width - line) - 24
            x: line > scDisplay.width / 2 ? 12 : line + 12
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: Component { Row {
                objectName: "EngineX_Shadow_Busy"
                spacing: 8
                transformOrigin: Item.Left
                scale: Math.min(1, scDisplay.height / 40, scBusy.room / width)
                Item {
                    width: 32; height: 32
                    visible: scDisplay.busyState > 0 && scDisplay.busyState < 4
                    readonly property real share: scDisplay.sample ? scDisplay.sample.progress : 0
                    ScStock.ProgressRing {
                        anchors.fill: parent; visible: parent.share > 0
                        progress: parent.share
                        backgroundColor: Style.surface03Color; ringColor: Style.font02Color; strokeWidth: 2
                    }
                    ScStock.ProgressRing {
                        id: scTurning
                        anchors.fill: parent; visible: !(parent.share > 0)
                        progress: 0.25
                        backgroundColor: Style.surface03Color; ringColor: Style.font02Color; strokeWidth: 2
                        RotationAnimator on rotation { running: scTurning.visible; from: 0; to: 360; duration: 1000; loops: Animation.Infinite }
                    }
                }
                Text { textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    color: Style.font02Color; font: Style.fontH1
                    readonly property int retried: scDisplay.busyState > 3 || ["network", "timeout"].indexOf(scBusy.why) >= 0 ? 1 : 0
                    text: ([(Math.scI18n ? Math.scI18n.t("Загрузка…") : "Загрузка…"), (Math.scI18n ? Math.scI18n.t("Загрузка…") : "Загрузка…"), (Math.scI18n ? Math.scI18n.t("Ожидание анализа накопителя") : "Ожидание анализа накопителя"), (Math.scI18n ? Math.scI18n.t("Файл недоступен") : "Файл недоступен"), (Math.scI18n ? Math.scI18n.t("Не удалось открыть файл за отведённое время.") : "Не удалось открыть файл за отведённое время."), (Math.scI18n ? Math.scI18n.t("Не удалось загрузить по сети.") : "Не удалось загрузить по сети.")][scDisplay.busyState - 1] || {streaming: (Math.scI18n ? Math.scI18n.t("В режиме Streaming нельзя скопировать файл с CDJ.") : "В режиме Streaming нельзя скопировать файл с CDJ."), link: (Math.scI18n ? Math.scI18n.t("В режиме rekordbox Link нельзя скопировать файл с CDJ.") : "В режиме rekordbox Link нельзя скопировать файл с CDJ."), media: (Math.scI18n ? Math.scI18n.t("С CD или второго USB-накопителя нельзя скопировать файл с CDJ.") : "С CD или второго USB-накопителя нельзя скопировать файл с CDJ."), network: (Math.scI18n ? Math.scI18n.t("Не удалось загрузить по сети.") : "Не удалось загрузить по сети."), timeout: (Math.scI18n ? Math.scI18n.t("Не удалось открыть файл за отведённое время.") : "Не удалось открыть файл за отведённое время.")}[scBusy.why] || " ") + [" ", " " + (Math.scI18n ? Math.scI18n.t("Повторная попытка…") : "Повторная попытка…")][retried]
                }
            } }
        }
        // Covers remote Stems, needle-drop, grid editing and transport touch targets;
        // only presses inside the shadow header's time display flip Elapsed/Remaining.
        MouseArea { objectName: "EngineX_ShadowBlocker"; anchors.fill: parent; acceptedButtons: Qt.AllButtons; preventStealing: true; function handlePress(x, y) { return !scDisplay.graphical && typeof scHeaderLoader !== "undefined" && scHeaderLoader.item ? scHeaderLoader.item.tryFlipTime(x, y) : false } onPressed: function(mouse) { handlePress(mouse.x, mouse.y) }; onWheel: function(wheel) { wheel.accepted = true } }
    }

    Rectangle {
        objectName: "EngineX_PairedEmpty"
        visible: typeof root !== "undefined" && !!root && root.scPairedEmpty > 0 && root.scPairedEmpty === scDisplay.deck
        anchors.centerIn: parent
        z: 10
        width: scPairedEmptyText.implicitWidth + 24
        height: scPairedEmptyText.implicitHeight + 12
        radius: 4
        color: "#d0000000"
        Text {
            id: scPairedEmptyText
            anchors.centerIn: parent
            textFormat: Text.PlainText
            color: "#dddddd"
            font.pixelSize: 18
            text: (Math.scI18n ? Math.scI18n.t("Нет сопряжённого плеера") : "Нет сопряжённого плеера")
        }
    }
}
