import QtQuick
import QtQml
import QtQuick.Controls

import airQuick 1.0
import Planck 1.0
import StateMap 1.0
import EngineOS.UI.Style 1.0

import Common
import "Items"
import "Items/Base"
import "Items/Hardware/Check"
import "PropertyFilter"
import "Views"
import "Views/PhotoAlbum"
import "Views/Screensaver"
import "Views/ATDebug"

AIRMainWindow {
    id: root
    objectName: "EmbeddedMainWindow"

    width: planckQuickView.nativeScreenSize.width
    height: planckQuickView.nativeScreenSize.height

    foreground.parent: uiContainer

    property alias transformed: uiContainer

    readonly property var decks: Planck.getProperty("/GUI/Decks/Decks").translator.entries
    readonly property var activeDecks: Planck.getProperty("/GUI/Decks/ActiveDecks").translator.entries
    readonly property var passiveDecks: Planck.getProperty("/GUI/Decks/PassiveDecks").translator.entries

    readonly property QObjProperty pQuit: Planck.getProperty("/Client/Quit")
    readonly property bool isQuitting: pQuit && pQuit.translator ? pQuit.translator.state : false

    property bool isVirtualConsole: false

    onCreateComponentErrorStringChanged: {
        if (createComponentErrorString) {
            let pQmlWarnings = Planck.getProperty("/GUI/QmlWarnings")
            if (pQmlWarnings.translator) {
                pQmlWarnings.translator.string += createComponentErrorString
            }
        }
    }

    readonly property bool messageBoxOpen: root.foreground.children.some(child => child instanceof DialogBase)

    function closeDialogs() {
        Planck.getProperty("/GUI/CloseDialogs").translator.state = true
    }


    property var scLightingBackend: null
    Item {
        Component.onCompleted: {
            // Resolve the native context object outside the SoundSwitch type/namespace.
            // This URL labels inline source; no extra resource file is loaded.
            try {
                const scopeUrl = "qrc:/Skins/Common/Items/" + "EngineLightingBackend.qml"
                const helper = Qt.createQmlObject('import QtQml 2.12; import SoundSwitchHost 1.0; QtObject { readonly property var backend: SoundSwitch }', root, scopeUrl)
                root.scLightingBackend = helper ? helper.backend : null
            } catch (e) {}

            if (typeof Config !== "undefined" && Config && Config.integrations && Config.integrations.soundSwitch && Config.integrations.soundSwitch.isLightingIntegrationToggleable === false) {
                const ssEn = Planck.getProperty("/GUI/SoundSwitchViewEnabled")
                if (ssEn && ssEn.translator) ssEn.translator.state = true
            }
        }
    }

	// EngineX UI mod: settings owned by stream-sync (see pkg/webui/ui_settings.go).
	property string scVersion: ""
	property string scLang: "en"
	property string scWave: "denon"
	property string scQuality: "flac"
	property string scNeteaseMode: "official"
	property bool scMasterLimiter: false // #58, applied by engine_ui_hook.c
	property bool scAutoGain: false // #64, applied by engine_ui_hook.c
	property bool scHifiOutput: false // #172, applied by engine_ui_hook.c
	// #55: retain the saved preference, but fail closed until a bounded native
	// per-track adapter is verified. See AUTO_ANALYZE.md. No drive/toggle handler
	// may submit a whole-library scan or guess an ITrackDataPtr payload.
	property bool scAutoAnalyze: false
	readonly property bool scAutoAnalyzeAvailable: false
	property bool scOmniSource: false // #62, served by the streaming gateway
	property bool scRemoteLoad: false // LAN API loads a track onto an idle deck (off by default)
	property bool scProlinkShare: false // #59/#63, Pro DJ Link (announce + browse + export)
	property bool scSdHighSpeed: false // RK3288 SD High Speed (50 MHz), off by default
	property bool scSdHighSpeedPending: false
	// #49: the decks this player owns in the 4-deck layout ("13", "24", "12", "1", "2";
	// empty: no 4-deck layout). Engine refuses loading the others (LoadToDeckFilter).
	property string scFourDeckRole: ""
	// The board (device tree), not Config.device.isPlayer: the 4-deck layout turns a
	// player into a non-player inside Engine (#49).
	property bool scPlayer: false
	readonly property string scBoard: typeof Config !== "undefined" && Config && Config.device ? String(Config.device.name || "") : ""
	readonly property bool scIsPlayerBoard: scPlayer || ["JP07", "JP08", "JP13", "JP14"].indexOf(scBoard) >= 0
	readonly property bool scHasMixer: !scIsPlayerBoard
	// Hook features the running Engine has off (hook-disable.conf): their rows hide.
	// Empty when stream-sync does not know: every row stays.
	property var scFeaturesOff: []
	function scOff(name) { return scFeaturesOff.indexOf(name) >= 0 }
	// A shadow deck that stays paused while Engine's waveform follows the source's
	// position (the hook reads the feed stream-sync writes). Off, or on an Engine the
	// hook has not verified, the shadow deck plays as before.
	// Only when stream-sync says the running hook moves the line (GET /v1/enginex/ui): a
	// hook that does not know the feature lists it nowhere, and a copy left paused under it
	// would stand still.
	property bool scHookFollows: false
	readonly property bool scPausedShadowFollow: scHookFollows && !scOff("shadow-paused-follow")
	property var scShadowFeedSent: ({})
	// Bit d: Deck d is a paused copy fed a playing source. Engine moves it only at the follower's seeks, about once a
	// second, so TrackPosition and BeatNumber step two beats at a time there: its #151 count runs on the source's line,
	// stepped by this clock just past each beat line. No clock otherwise.
	property int scShadowFeedPlaying: 0
	Timer {
		interval: 250; repeat: true
		running: root.scShadowFeedPlaying !== 0 && root.scCueCountdown
		onTriggered: interval = root.scCueFeedTick()
	}
	function scCueFeedTick() {
		let wait = 250
		for (let d = 1; d <= 4; d++) {
			const t = d === 1 ? scCueTable1 : d === 2 ? scCueTable2 : d === 3 ? scCueTable3 : scCueTable4
			const f = t ? scCueFeedLine(d) : null
			if (!f) continue
			scCueStep(d)
			const bpm = t.p.bpm ? t.p.bpm.unnormalized : 0, beat = scCuePlayhead(t).beat
			if (bpm > 0 && beat >= 0) wait = Math.min(wait, (1 - (beat - Math.floor(beat))) * t.sr * 60 / bpm / f.rate)
		}
		return Math.max(20, Math.min(250, Math.ceil(wait) + 12))
	}
	// The source's line on a paused copy: samples now and samples per ms, or null (Engine's own playhead counts).
	function scCueFeedLine(d) {
		const at = scPausedShadowFollow && ((scShadowEngineMask >> d) & 1) ? scShadowAt[d] : null
		if (!at || !at.ready || !at.sourcePlaying || at.scratch || !(at.sampleRate > 0) || !(at.rate > 0) || !isFinite(at.sourceTarget)) return null
		const el = Date.now() - at.sourceAt
		if (!(el >= 0 && el <= 3000)) return null
		let ms = at.sourceTarget + el * at.rate
		if (at.loop && at.loop.out > at.loop.in && ms > at.loop.out) ms = at.loop.in + (ms - at.loop.in) % (at.loop.out - at.loop.in)
		return {pos: ms * at.sampleRate / 1000, rate: at.rate * at.sampleRate / 1000}
	}
	// The source's position as stream-sync sent it (at.feedMs at its own clock's
	// at.feedAt), not carried to now here: stream-sync dates the record by that clock, so
	// a busy GUI thread does not move the line. Sent when it changes, and every 250 ms.
	function scShadowFeed(d, e, at, rate) {
		const bit = 1 << d, fed = root.scPausedShadowFollow && !!at && at.ready && at.sampleRate > 0 && isFinite(at.feedMs) && rate > 0
		if (((scShadowFeedPlaying & bit) !== 0) !== fed) scShadowFeedPlaying ^= bit
		if (!root.scPausedShadowFollow) return
		const sr = at && at.ready ? at.sampleRate : 0, now = Date.now()
		const on = sr > 0 && isFinite(at.feedMs) && isFinite(rate)
		const key = on ? String(e.id || e.path || "") : ""
		const loop = on && at.loop ? at.loop : null
		const sent = on ? key + " " + at.feedAt + " " + at.feedMs + " " + rate + " " + (loop ? loop.in + "-" + loop.out : "") + " " + Math.floor(now / 250) : "off"
		if (scShadowFeedSent[d] === sent || (!on && scShadowFeedSent[d] === undefined)) return
		scShadowFeedSent[d] = sent
		const req = new XMLHttpRequest()
		req.open("POST", "http://127.0.0.1:8080/v1/enginex/shadow/position-feed")
		req.setRequestHeader("Content-Type", "application/json")
		req.send(JSON.stringify(on ? {deck: Number(d), key: key, active: true, at: at.feedAt,
			positionSamples: at.feedMs * sr / 1000, rateSamplesPerSec: rate * sr,
			loopInSamples: loop ? loop.in * sr / 1000 : 0, loopOutSamples: loop ? loop.out * sr / 1000 : 0} : {deck: Number(d), active: false}))
	}
	readonly property bool scCanFourDeck: scIsPlayerBoard || ["JC11", "JC11S", "JP21", "JP24"].indexOf(scBoard) >= 0
	readonly property bool scHasAutoLoopKnob: typeof Config !== "undefined" && Config && Config.device && Config.device.hasAutoLoopKnob !== undefined ? !!Config.device.hasAutoLoopKnob : ["NH08", "NH08S", "NH10"].indexOf(scBoard) < 0
	readonly property bool scIsMixstream: typeof Config !== "undefined" && Config && Config.audio && Config.audio.fx && Config.audio.fx.hasNHFx !== undefined ? !!Config.audio.fx.hasNHFx : ["NH08", "NH08S", "NH10"].indexOf(scBoard) >= 0
	readonly property bool scHasStemsEq: scHasMixer && (typeof Config !== "undefined" && Config && Config.audio ? !!Config.audio.hasStemsLevel : false)
	readonly property bool scIsAZ04: ["JP24", "RMZ2"].indexOf(scBoard) >= 0
	readonly property bool scHasJogWheel: !scIsPlayerBoard && !(typeof Config !== "undefined" && Config && Config.device && Config.device.hasMotorizedPlatters) && ["JP08", "JP14", "RMZ2"].indexOf(scBoard) < 0
	readonly property var scTransitionFxView: typeof PlanckGUI !== "undefined" && PlanckGUI && PlanckGUI.views ? (PlanckGUI.views.transitionFx || null) : null
	readonly property bool scHasStockTransitionTile: typeof Config !== "undefined" && Config && Config.audio && Config.audio.fx && Config.device
		? (!!Config.audio.fx.hasTransitionFx && !Config.device.hasHardwareFaderFxButtons && !!scTransitionFxView)
		: false
	readonly property bool scHasHardwareFaderFxButtons: typeof Config !== "undefined" && Config && Config.device ? !!Config.device.hasHardwareFaderFxButtons : false
	Connections {
		target: root.scTransitionFxView
		ignoreUnknownSignals: true
		function onEnabledChanged() {
			if (!root.scUiLoaded || !root.scHasMixer || !root.scTransitionFxView) return
			const on = !!root.scTransitionFxView.enabled
			if (on !== root.scUpfaderEcho) {
				root.scUpfaderEcho = on
				root.scCall("upfaderEcho=" + (on ? "1" : "0"))
			}
		}
	}
	function scSetTransitionFx(vfx, on, upfaderOnly) {
		if (!vfx) return
		if (!on) {
			vfx.enabled = false
			return
		}
		const opts = vfx.triggerSourceOptions
		if (opts && opts.length > 0) {
			const idx = upfaderOnly ? 1 : 2
			const val = opts[idx] !== undefined ? opts[idx] : opts[opts.length - 1]
			if (val !== undefined) vfx.setTriggerSource(String(val))
		}
		vfx.enabled = true
	}
	readonly property string scPackBuildTag: ""
	property string scBuildTag: ""
	function scAboutBuildTag() {
		if (scBuildTag && scPackBuildTag && scBuildTag !== scPackBuildTag) return scBuildTag + " / ui " + scPackBuildTag
		return scBuildTag || scPackBuildTag
	}
	function scDeckLocked(deck) { const isLine = !!(scShadowDisplay[deck] && scShadowDisplay[deck].lineIn); return scFourDeckRole !== "" && (isLine || scFourDeckRole.indexOf(String(deck)) < 0) && (scPlayer || !!scShadowData(deck) || (((scShadowEngineMask >> deck) & 1) === 1 && !!(scShadowAt[deck] && scShadowAt[deck].path))) }
	// Swipe left loads the role's first deck, swipe right its second (0: stock).
	function scSwipeDeck(right) { return scFourDeckRole === "" ? 0 : parseInt(scFourDeckRole[right ? scFourDeckRole.length - 1 : 0]) }
	property bool scFourDeckOn: false // the saved switch; Engine applies it on restart
	property string scFourDeckRoleSetting: "auto"
	// #201 Paired Player: Engine's own 2-deck view of the 4-deck layout (Layout -> Decks
	// "2 Decks", Waveforms "2 Waveforms") shows one deck per side, that side's Layer A/B
	// (/GUI/Decks/DeckLeft|DeckRight/Layer). This unit's side follows its Layer button as
	// in the 4-deck view; the other side follows the other player's active layer.
	property bool scPairedSetting: false // the saved switch
	readonly property bool scPairedOn: scPairedSetting && scIsPlayerBoard && scPairedLanes(scFourDeckRole, 0, scShadowEmptyArray) !== null
	// Lane 1 (this unit) on top: a 2+4 player is the stock right side, drawn swapped.
	readonly property bool scPairedSwap: scPairedOn && (scFourDeckRole === "24" || scFourDeckRole === "2")
	property int scPairedEmpty: 0 // lane 2's deck while no other player is there: the lane says so
	property bool scPairedDirty: false
	// Entering Paired Player (live from 4 Decks): the next /shadow answer goes through scShadowApplyAll even when
	// the peer did not change (an idle or All CDJ Mode reply is otherwise skipped), so lane 2 and "No paired player" show at once.
	onScPairedOnChanged: { scPairedDirty = true; if (!scPairedOn) scPairedEmpty = 0; else { scShadowIdle = false; scShadowResponseVersion = ""; scShadowVer = 0 } }
	property int scShadowActiveDeck: 0 // this unit's deck on its active layer, as last posted
	function scLayerPath(role) { return role === "24" || role === "2" ? "/GUI/Decks/DeckRight/Layer" : "/GUI/Decks/DeckLeft/Layer" }
	// role: this unit's 4-deck role; layer: its own side's Layer (0 A, 1 B); decks: the
	// /shadow reply. Lane 1 is this unit's active deck; lane 2 the other player's deck
	// on its active layer (active), else (a CDJ, an older EngineX) the first with a
	// track, else that side's Layer A deck; missing: no other player at all. null: the
	// role has no such pair (1+2, 3+4 keep the 4-deck view).
	function scPairedLanes(role, layer, decks) {
		const peer = {"13": [2, 4], "1": [2, 4], "24": [1, 3], "2": [1, 3]}[role]
		if (!peer) return null
		const lane1 = parseInt(role[layer === 1 ? role.length - 1 : 0])
		let lane2 = 0, seen = false
		for (const e of decks) if (peer.indexOf(e.deck) >= 0) { seen = true; if (e.active === true && !lane2) lane2 = e.deck }
		if (!lane2) for (const e of decks) if (peer.indexOf(e.deck) >= 0 && (e.key || e.path || e.loading)) { lane2 = e.deck; break }
		if (!lane2) lane2 = peer[0]
		return {lane1: lane1, lane2: lane2, side: scLayerPath(peer[0] === 2 ? "24" : "13"), layer: lane2 === peer[1] ? 1 : 0, missing: !seen}
	}
	// Puts the other player's side on its active layer; Engine's 2-deck view follows.
	function scPairedFollow(decks) {
		const own = root.scTr(scLayerPath(scFourDeckRole))
		const m = scPairedLanes(scFourDeckRole, own && own.index === 1 ? 1 : 0, decks)
		if (!m) return
		const side = root.scTr(m.side)
		if (side && side.index !== m.layer) side.index = m.layer
		const empty = m.missing ? m.lane2 : 0
		if (empty !== scPairedEmpty) scPairedEmpty = empty
	}
	// Engine's own deck and waveform counts for the view: 2 + 2 paired, else 4 + 4.
	function scPairedApplyLayout() {
		const m = scViewControls()
		if (!m || !m.deckCount || !m.waveformCount || !(m.deckCount.settingNames && m.deckCount.settingNames.length >= 2)) return false
		const n = scPairedOn ? 0 : m.deckCount.settingNames.length - 1
		if (m.deckCount.currentIndex !== n) m.deckCount.setCurrentIndex(n)
		const w = scPairedOn ? 0 : m.waveformCount.settingNames.length - 1
		if (m.waveformCount.currentIndex !== w) m.waveformCount.setCurrentIndex(w)
		return true
	}
	property string scShadowMode: "auto" // from /v1/enginex/ui: auto (each slot by its source), engine or cdj (every source down one path)
	property int scShadowLineMask: 0 // Engine mode on a console: bit N = a CDJ is on Deck N's Line In, where only the display renderer draws its waveform
	property bool scShadowDisplayOnly: true // the /shadow response is authoritative; missing means the safe default. What a deck without its own displayOnly follows
	property int scShadowEngineMask: 0 // per slot: bit N = Deck N goes through Engine (load, seek, speed); clear = the display renderer draws it and Engine is left alone
	property var scShadowDisplay: ({})
	property var scShadowDisplayRequests: ({})
	property var scShadowGridCache: ({})
	property var scShadowLiveCueCache: ({})
	property int scShadowFrame: 0
	readonly property int scShadowExpiryMs: 3000
	// When stream-sync last confirmed the shadow state (an unchanged version counts):
	// a plain object, so no binding re-evaluates on every long-poll reply.
	readonly property var scShadowLive: ({seen: 0})
	// The display renderer draws deck d: a display slot, or an Engine slot it covers while the track is on its way (scShadowCovers).
	function scShadowVisible(d) { return d >= 1 && d <= 4 && (((scShadowEngineMask >> d) & 1) === 0 || !!scShadowDisplay[d]) && scDeckLocked(d) }
	function scShadowDeckFor(item) {
		// Stock skins put the deck on different wrappers (deckIndex / deckData / deckView).
		for (let p = item; p; p = p.parent) {
			for (const data of [p, p.deckData, p.deckView && p.deckView.deckData, p.view && p.view.deckData]) {
				const d = data && Number(data.deckIndex)
				if (d >= 1 && d <= 4) return d
			}
		}
		return 0
	}
	function scShadowData(d) { return scShadowDisplay[d] || null }
	// How fast a shadow deck's position runs on this player's clock: the rate stream-sync
	// measured (the other player's audio clock, its pitch beyond 0.01 %), else by the pitch.
	function scShadowRate(s) { return s.rate > 0 ? s.rate : Math.max(0, 1 + s.pitch / 100) }
	function scShadowPosition(s, now) {
		if (!s) return 0
		// Unchanged replies keep a sample alive: carry it on until 3 s after the last one.
		const alive = Math.max(s.at, scShadowLive.seen) + scShadowExpiryMs
		const elapsed = s.stale ? 0 : Math.max(0, Math.min(now, alive) - s.at)
		const pos = Math.max(0, s.positionMs + (s.playing && !s.scratch ? elapsed * scShadowRate(s) : 0))
		return s.meta && s.meta.durationMs > 0 ? Math.min(s.meta.durationMs, pos) : pos
	}
	// Binary searches keep the source grid and #151 independent of Engine's empty slots.
	function scShadowBeatIndex(beats, ms) {
		let lo = 0, hi = beats.length
		while (lo < hi) { const mid = (lo + hi) >> 1; if (beats[mid].ms < ms) lo = mid + 1; else hi = mid }
		return lo
	}
	function scShadowBeatAt(beats, ms) {
		if (beats.length < 2) return NaN
		const i = Math.max(0, Math.min(beats.length - 2, scShadowBeatIndex(beats, ms) - 1))
		const a = beats[i], b = beats[i + 1]
		if (!(b.ms > a.ms)) return NaN
		return a.number + (ms - a.ms) / (b.ms - a.ms) * (b.number - a.number)
	}
	function scShadowGrid(d, meta, start, end) {
		const beats = meta && meta.beats || []
		const a = scShadowBeatIndex(beats, start), b = Math.min(a + 512, scShadowBeatIndex(beats, end))
		const c = scShadowGridCache[d]
		if (c && c.beats === beats && c.a === a && c.b === b) return c.rows
		const rows = beats.slice(a, b)
		scShadowGridCache[d] = {beats: beats, a: a, b: b, rows: rows}
		return rows
	}
	function scShadowNextCue(d) {
		const s = scShadowData(d), m = s && s.meta
		if (!m) return null
		const pos = scShadowPosition(s, Date.now())
		let best = null
		const cues = scShadowCuesFor(d, s) // indexed: for...of allocates an iterator per 200 ms tick
		for (let i = 0; i < cues.length; i++) { const c = cues[i]; if (c.i > 0 && c.ms > pos + 50 && (!best || c.ms < best.ms)) best = c }
		if (!best) return null
		const beats = m.beats || []
		const totalBeats = scCueBeatsLeft(scShadowBeatAt(beats, pos), scShadowBeatAt(beats, best.ms))
		if (!(totalBeats >= 0 && totalBeats <= 2048)) return null
		const bars = Math.floor(totalBeats / 4)
		return {text: String(bars) + "." + ((Math.floor(totalBeats) % 4) + 1),
			label: String(best.n || "").slice(0, 32), color: best.c || "#26a6ff", urgent: bars < 4}
	}
	function scShadowCuesFor(d, s) {
		const m = s && s.meta
		if (!m) return scShadowEmptyArray
		if (!Array.isArray(s.liveCues) || !(m.sampleRate > 0)) return m.cues || scShadowEmptyArray
		const c = scShadowLiveCueCache[d], raw = s.liveCues
		let same = !!c && c.key === s.key && c.rate === m.sampleRate && c.cuePos === s.cuePos && c.raw.length === raw.length
		if (same) for (let i = 0; i < raw.length; i++) {
			const a = c.raw[i], b = raw[i]
			if (a.i !== b.i || a.p !== b.p || a.n !== b.n || a.c !== b.c) { same = false; break }
		}
		if (same) return c.rows
		const rows = []
		for (let i = 0; i < raw.length; i++) {
			const q = raw[i], ms = q.p / m.sampleRate * 1000
			if (q.i >= 1 && q.i <= 8 && isFinite(ms) && ms >= 0 && ms <= m.durationMs)
				rows.push({i: q.i, ms: ms, n: q.n || "", c: q.c || "#26a6ff"})
		}
		if (isFinite(s.cuePos) && s.cuePos >= 0 && s.cuePos / m.sampleRate * 1000 <= m.durationMs)
			rows.push({i: 0, ms: s.cuePos / m.sampleRate * 1000, n: "CUE", c: "#ffffff"})
		else if (s.cuePos === undefined) for (const q of m.cues || scShadowEmptyArray) if (q.i === 0) rows.push(q)
		for (const q of m.cues || scShadowEmptyArray) if (q.i === 9) rows.push(q)
		scShadowLiveCueCache[d] = {key: s.key, rate: m.sampleRate, cuePos: s.cuePos, raw: raw, rows: rows}
		return rows
	}
	function scShadowAsset(url) {
		// Assets are display resources served by the gateway, never Engine track paths.
		if (!url) return ""
		return url[0] === "/" ? "http://127.0.0.1:8080" + url : /^https?:/.test(url) ? url : ""
	}
	property var scShadowDisplayText: ({}) // per deck: the newest display reply applied
	function scShadowDisplayFetch(d, key) {
		const s = scShadowData(d)
		if (!scShadowVisible(d) || !s || !key || s.key !== key || s.metadataOnly) return
		const old = scShadowDisplayRequests[d]
		if (old && old.key === key && ((old.busy && Date.now() - old.started < 10000) || Date.now() < old.next)) return
		if (s.meta && !s.meta.detailPending) return // completed overview-only is a valid fallback
		const req = {key: key, busy: true, started: Date.now(), next: 0, tries: old && old.key === key ? old.tries + 1 : 1}
		scShadowDisplayRequests[d] = req
		const x = new XMLHttpRequest()
		x.open("GET", "http://127.0.0.1:8080/v1/enginex/shadow/display?deck=" + d + "&key=" + encodeURIComponent(key))
		x.onreadystatechange = function() {
			if (x.readyState !== 4 || root.scShadowDisplayRequests[d] !== req) return
			req.busy = false
			req.next = Date.now() + Math.min(8000, 500 * Math.pow(2, Math.min(req.tries - 1, 4)))
			const current = root.scShadowData(d)
			if (!root.scShadowVisible(d) || !current || current.key !== key) return
			try {
				if (x.status !== 200) return // including 404: retry this key on the metadata timer
				// A safety retry that brings the same pending reply: keep the meta object
				// (a new one re-creates every tile, grid and cue delegate for nothing).
				const text = x.responseText, last = root.scShadowDisplayText[d]
				if (current.meta && last && last.key === key && last.text === text) {
					if (current.meta.detailPending) req.next = Date.now() + Math.min(30000, 2000 * Math.pow(2, Math.min(req.tries - 1, 4)))
					return
				}
				const m = JSON.parse(text)
				if (m.key !== key) return
				root.scShadowDisplayText[d] = {key: key, text: text}
				// Pending detail: each reply is a 10+ kB JSON with every beat (hundreds of
				// objects). stream-sync says when the detail is ready (displayDetail),
				// which re-reads it at once; until then only a slow safety retry.
				if (m.detailPending) req.next = Date.now() + Math.min(30000, 2000 * Math.pow(2, Math.min(req.tries - 1, 4)))
				const next = Object.assign({}, root.scShadowDisplay)
				next[d] = Object.assign({}, current, {meta: m})
				root.scShadowDisplay = next
				root.scGcLoadSeq++ // the parse garbage of a 10+ kB display reply
			} catch (err) { console.warn("EngineX shadow display: " + err) }
		}
		x.send()
	}
	// The shadow decks' cue countdown clock: only while one of them plays. Every
	// tick re-evaluates each deck view's countdown (~36 V4 allocations). The count
	// changes on beats, so a tick lands just past the coming one: on a fixed 200 ms
	// tick a 120 BPM count moved 400 or 600 ms apart, never on the beat.
	function scShadowAnyPlaying(m) {
		for (let d = 1; d <= 4; d++) if (m[d] && m[d].playing && !m[d].stale) return true
		return false
	}
	Timer {
		interval: 200; repeat: true
		running: root.scFourDeckRole !== "" && root.scShadowEngineMask !== 30 && root.scShadowAnyPlaying(root.scShadowDisplay)
		onTriggered: root.scShadowFrame = (root.scShadowFrame + 1) & 0xffff
	}
	Timer {
		interval: 500; repeat: true; running: root.scFourDeckRole !== "" && root.scShadowEngineMask !== 30
		onTriggered: {
			for (let d = 1; d <= 4; d++) {
				const s = root.scShadowData(d)
				if (s && s.key) root.scShadowDisplayFetch(d, s.key)
			}
		}
	}
	// V4 collects stop-the-world on the GUI thread: 100-180 ms on SC5000 for the
	// stock heap plus ours, i.e. a visible hitch of every moving waveform. Start
	// each playback on a clean heap instead: collect once when every deck on this
	// screen (own and shadow) has stopped, and once after a track or its display
	// data finished loading while nothing plays. Never while a deck plays.
	property int scGcLoadSeq: 0
	property int scGcRuns: 0
	property real scGcLastMs: 0
	property var scGcProps: null
	property var scGcState: ({armed: true, quietSince: 0, lastRun: -Infinity, loadSig: 0, loadSeq: 0, loadAt: 0, followAt: 0}) // start-up garbage counts as a stop
	function scGcCheck() {
		const now = Date.now(), g = scGcState
		let p = scGcProps
		if (!p) {
			p = []
			for (let d = 1; d <= 4; d++) p.push({play: scTr("/Engine/Deck" + d + "/PlayState"), cmd: scTr("/Engine/Deck" + d + "/Play"), length: scTr("/Engine/Deck" + d + "/Track/TrackLength")})
			if (!p[0].play || !p[0].cmd || !p[0].length) return false // wait for deck 1 to build
			scGcProps = p
		}
		let playing = false, sig = 0
		for (let d = 1; d <= 4; d++) {
			// Playing also means a held CUE preview: PlayState stays false while it
			// sounds and scrolls (scShadowTick's sample, own decks), or the Play command.
			const x = p[d - 1], s = scShadowDisplay[d], own = scShadowPrev[d]
			if ((x.play && x.play.state) || (x.cmd && x.cmd.state) || (own && own.playing) || (s && s.playing && !s.stale)) playing = true
			sig = sig * 31 + (x.length ? x.length.unnormalized || 0 : 0)
		}
		if (sig !== g.loadSig || scGcLoadSeq !== g.loadSeq) { g.loadSig = sig; g.loadSeq = scGcLoadSeq; g.loadAt = now }
		if (playing) { g.armed = true; g.quietSince = 0; g.loadAt = 0; g.followAt = 0; return false }
		if (!g.quietSince) g.quietSince = now
		// 1.5 s settle: a cue-play tap or a quick pause/play must not collect.
		const stopped = g.armed && now - g.quietSince >= 1500
		const loaded = g.loadAt > 0 && now - g.loadAt >= 1500
		// Engine keeps loading (waveform, analysis, library) for seconds after the
		// length is known: collect once more 6 s on if the deck still rests.
		const follow = g.followAt > 0 && now >= g.followAt
		// 3 s apart: a load and its display data arriving a moment later both count.
		if (!(stopped || loaded || follow) || now - g.lastRun < 3000) return false
		g.followAt = loaded ? now + 6000 : 0
		g.armed = false; g.loadAt = 0; g.lastRun = now
		gc()
		scGcRuns++; scGcLastMs = Date.now() - now
		return true
	}
	Timer { interval: 500; repeat: true; running: true; onTriggered: root.scGcCheck() }
	// True when e shows exactly what s shows: the peer's 500 ms heartbeats and
	// steady playback then only move the extrapolation anchor (read imperatively
	// by the displays) instead of re-running every shadow binding per reply.
	function scShadowSameSample(s, key, e) {
		if (s.key !== key || s.name !== (e.name || "") || s.title !== (e.title || "") || s.artist !== (e.artist || "") || s.keyName !== (e.keyName || "") ||
			s.playing !== !!e.playing || s.scratch !== !!e.scratch || s.stale !== !!e.stale || s.metadataOnly !== !!e.metadataOnly || s.lineIn !== !!e.lineIn || s.pitch !== (Number(e.pitch) || 0) ||
			s.cuePos !== (typeof e.cuePos === "number" ? e.cuePos : undefined) || s.master !== !!e.master ||
			s.lead !== (e.lead !== undefined && e.lead !== null ? !!e.lead : !!e.master) || s.sync !== !!e.sync || s.keylock !== !!e.keylock ||
			s.bpm !== (Number(e.bpm) || 0) || s.currentBpm !== (Number(e.currentBpm) || 0) || s.range !== (Number(e.range) || 0) ||
			s.loading !== !!e.loading || s.displayDetail !== !!e.displayDetail || s.progress !== (Number(e.progress) || 0) || s.error !== (e.error || "") ||
			s.engine !== !!e.engine || s.copying !== !!e.copying || s.durationMs !== (Number(e.durationMs) || 0) || s.fallback !== (e.fallback || "")) return false
		if (Array.isArray(e.cues)) {
			const a = s.liveCues, b = e.cues
			if (!Array.isArray(a) || a.length !== b.length) return false
			for (let i = 0; i < b.length; i++) if (a[i].i !== b[i].i || a[i].p !== b[i].p || a[i].n !== b[i].n || a[i].c !== b[i].c) return false
		}
		return true
	}
	function scShadowApplyDisplay(decks) {
		const now = Date.now()
		let next = null // copied on the first real change only
		for (let d = 1; d <= 4; d++) {
			let e = null
			for (let i = 0; i < decks.length; i++) if (Number(decks[i].deck) === d) { e = decks[i]; break }
			const old = scShadowData(d)
			const isLine = !!(e && e.lineIn)
			if (!e || scFourDeckRole === "" || (!isLine && scFourDeckRole.indexOf(String(d)) >= 0) || !(e.key || e.loading)) {
				if (old) { if (!next) next = Object.assign({}, scShadowDisplay); delete next[d] }
				delete scShadowDisplayRequests[d]; delete scShadowGridCache[d]; delete scShadowLiveCueCache[d]
				continue
			}
			const key = String(e.key || ""), pos = Number(e.positionMs) || 0, at = Number(e.at) || now
			const same = !!old && scShadowSameSample(old, key, e)
			if (same) {
				// Same picture: a paused deck at the same spot, or a playing one within
				// 12 ms of its line (the scroll keeps running within 12 ms too).
				// Refresh the anchor in place well before the 3 s expiry.
				const drift = old.playing && !old.scratch ? old.positionMs + (at - old.at) * scShadowRate(old) - pos : old.positionMs - pos
				if (Math.abs(drift) <= (old.playing ? (old.scratch ? 4 : 12) : 0)) {
					old.positionMs = pos; old.at = at; old.rate = Number(e.rate) || 0; old.beat = Number(e.beat) || 0
					continue
				}
			}
			// From the cover of an Engine load (header only, detail: false) to the display renderer, as on a
			// live switch to All CDJ Mode: start over, or the lane keeps the stretched overview for good.
			const fromCover = !!old && old.engine && !e.engine
			if (fromCover) { delete scShadowDisplayRequests[d]; delete scShadowDisplayText[d] }
			const sample = {key: key, name: e.name || "", title: e.title || "", artist: e.artist || "", keyName: e.keyName || "",
				playing: !!e.playing, scratch: !!e.scratch, stale: !!e.stale, metadataOnly: !!e.metadataOnly, positionMs: pos, at: at,
				pitch: Number(e.pitch) || 0, rate: Number(e.rate) || 0, lineIn: isLine,
				cuePos: typeof e.cuePos === "number" ? e.cuePos : undefined, master: !!e.master,
				lead: e.lead !== undefined && e.lead !== null ? !!e.lead : !!e.master, sync: !!e.sync, keylock: !!e.keylock,
				beat: Number(e.beat) || 0, bpm: Number(e.bpm) || 0, currentBpm: Number(e.currentBpm) || 0, range: Number(e.range) || 0, loading: !!e.loading, displayDetail: !!e.displayDetail,
				jumps: Number(e.jumps) || 0,
				progress: Number(e.progress) || 0, error: e.error || "", engine: !!e.engine, copying: !!e.copying, durationMs: Number(e.durationMs) || 0,
				fallback: e.fallback || "",
				meta: old && old.key === key && !fromCover ? old.meta : null,
				liveCues: Array.isArray(e.cues) ? (same ? old.liveCues : e.cues) : old && old.key === key ? old.liveCues : null}
			if (!next) next = Object.assign({}, scShadowDisplay)
			next[d] = sample
			if (!old || old.key !== key) delete scShadowDisplayRequests[d]
		}
		if (next) scShadowDisplay = next
		for (let d = 1; d <= 4; d++) {
			const s = scShadowDisplay[d]
			if (!s || !s.key || (s.meta && !s.meta.detailPending)) continue
			const r = scShadowDisplayRequests[d]
			if (s.meta && s.displayDetail && r && r.key === s.key && !r.busy) r.next = 0 // ready here now
			scShadowDisplayFetch(d, s.key)
		}
	}
	// #99: five Layout Manager views. Engine has three and forgets the selected one
	// at every start, and the 4-deck layout used to force its lanes over the user's
	// view. stream-sync keeps the active view and each one's layout (views.json);
	// Engine starts on the active view. A view never saved has the performance pads
	// off, and in the 4-deck layout four decks and four waveform lanes. Changes in
	// the Layout Manager go to the active view; Save View stores it at once.
	property bool scUiLoaded: false // scApply ran: the 4-deck role is known
	property int scViewActive: 1
	property var scViews: ({})
	property bool scViewsRead: false
	property bool scViewReady: false // the active view applied after this start
	property real scViewQuiet: 0 // no autosave until an applied view has settled
	property string scViewLast: ""
	// Assignment modules run in a separate QML engine. Send the shortcut here,
	// rather than through the stock policy's three-view/focus-dependent action.
	readonly property var scViewCycleRef: Planck.createProperty("EngineXCycleView", false, 3)
	readonly property var scViewCycleProperty: scViewCycleRef && Planck.getProperty("/GUI/Scripted/EngineXCycleView")
	// The button sets this action's state from the controller's QML engine (the MIDI
	// thread, its own property object), as stock's GlobalAction sets /GUI/CloseDialogs:
	// state = true stays latched until stock's notifier, enabled only while the state
	// is true, counts it and resets it. Presses made before that wait in the module
	// (scCyclePending) and are latched one by one, so each press is one step. A trigger() from
	// there is a pulse that is over before this engine reads the state, and its
	// "triggered" fires only on the calling object: neither reached this engine on
	// the left SC5000. The keyboard's trigger() runs in this engine and is seen.
	ActionTranslatorStateChangeNotifier {
		prop: root.scViewCycleProperty || null
		onChanged: root.scViewSelect(root.scViewActive % 5 + 1)
	}
	function scViewControls() {
		const c = PlanckGUI.views.performanceViewController
		if (!c || !c.deckController || !c.waveformController) return null
		return {deckStyle: c.deckController.deckStyleSetting, deckLayout: c.layoutController ? c.layoutController.layoutSetting : null,
			deckCount: c.deckController.deckCountSetting, waveformCount: c.waveformController.waveformCountSetting,
			waveformOrientation: c.waveformController.waveformOrientationSetting}
	}
	function scViewSnapshot() {
		const m = scViewControls()
		if (!m) return null
		const c = PlanckGUI.views.performanceViewController
		const s = {}
		for (const k in m) if (m[k] && m[k].currentName) s[k] = String(m[k].currentName)
		for (const [k, path] of [["pads", "/GUI/PadsViewEnabled"], ["fx", "/GUI/FxViewEnabled"]]) {
			const p = Planck.getProperty(path)
			if (p && p.translator) s[k] = !!p.translator.state
		}
		if (c.libraryView) s.library = !!c.libraryView.visibleSettingValue
		if (PlanckGUI.views.isPortrait) s.albumArt = !!c.deckController.albumArtVisible
		for (const [k] of scViewPrefs) s[k] = typeof root[k] === "boolean" ? root[k] : String(root[k])
		return s
	}
	// EngineX settings a view keeps too: [snapshot key = root property, /v1/enginex/ui query].
	readonly property var scViewPrefs: [["scWave", "waveform"], ["scUIScale", "uiScale"],
		["scTracklistWaveform", "tracklistWaveform"], ["scDualColumn", "browserDualColumn"], ["scCueCountdown", "cueCountdown"], ["scBeatJumpPads", "beatJumpPads"], ["scSwapLoopOrder", "swapLoopOrder"]]
	function scViewApply(s) {
		const m = scViewControls()
		if (!m || (scFourDeckRole !== "" && !(m.deckCount && m.deckCount.settingNames && m.deckCount.settingNames.length >= 2))) return false
		const c = PlanckGUI.views.performanceViewController
		for (const k in m) {
			const set = m[k], i = set && set.settingNames && typeof s[k] === "string" ? set.settingNames.indexOf(s[k]) : -1
			if (i >= 0 && set.currentName !== s[k]) set.setCurrentIndex(i)
		}
		for (const [k, path] of [["pads", "/GUI/PadsViewEnabled"], ["fx", "/GUI/FxViewEnabled"]]) {
			const p = Planck.getProperty(path)
			if (typeof s[k] === "boolean" && p && p.translator && !!p.translator.state !== s[k]) p.translator.state = s[k]
		}
		if (typeof s.library === "boolean" && c.libraryView && !!c.libraryView.visibleSettingValue !== s.library) c.libraryView.performanceLibraryEnableClicked()
		if (typeof s.albumArt === "boolean" && PlanckGUI.views.isPortrait && !!c.deckController.albumArtVisible !== s.albumArt) c.deckController.onDisplayAlbumArtClicked()
		const q = [] // a view saved before these keys keeps the current settings
		for (const [k, key] of scViewPrefs) {
			const want = s[k]
			if (typeof want === "boolean" && want !== !!root[k]) q.push(key + "=" + (want ? 1 : 0))
			else if (typeof want === "string" && want !== String(root[k])) q.push(key + "=" + encodeURIComponent(want))
		}
		if (q.length) scCall(q.join("&"))
		scViewQuiet = Date.now() + 3000
		scViewLast = ""; scViewDirty = true
		return true
	}
	property bool scViewSyncing: false
	readonly property var scViewCtrl: typeof PlanckGUI !== "undefined" && PlanckGUI && PlanckGUI.views && PlanckGUI.views.performanceViewController ? (PlanckGUI.views.performanceViewController.viewStateController || null) : null
	Connections {
		target: !root.scIsPlayerBoard && root.scViewReady ? root.scViewCtrl : null
		ignoreUnknownSignals: true
		function onCurrentViewChanged() {
			if (root.scViewSyncing || !root.scViewCtrl) return
			const idx = root.scViewCtrl.currentView
			if (idx < 0 || idx > 2) return
			const n = idx + 1
			root.scViewActive = n
			if (root.scViews[String(n)]) {
				root.scViewApply(root.scViews[String(n)])
			} else {
				root.scViewSyncing = true
				try {
					root.scViewCtrl.resetToDefault(idx)
				} finally {
					root.scViewSyncing = false
				}
				root.scViewQuiet = Date.now() + 3000
				root.scViewLast = ""; root.scViewDirty = true
			}
			root.scViewStore()
		}
	}
	function scViewOf(n) {
		return scViews[String(n)] || (scFourDeckRole !== "" ? {pads: false, deckCount: scPairedOn ? "2 Decks" : "4 Decks", waveformCount: scPairedOn ? "2 Waveforms" : "4 Waveforms"} : {pads: false})
	}
	function scViewApplySlot(n) {
		const saved = scViews[String(n)]
		const c = PlanckGUI.views.performanceViewController
		if (!scIsPlayerBoard) {
			const vsc = c && c.viewStateController
			if (!vsc) return false
			if (!saved && n >= 1 && n <= 3) {
				scViewSyncing = true
				try {
					if (vsc.currentView !== n - 1) vsc.currentView = n - 1
					vsc.resetToDefault(n - 1)
				} finally {
					scViewSyncing = false
				}
				scViewQuiet = Date.now() + 3000
				scViewLast = ""; scViewDirty = true
				return true
			}
			if (saved && n >= 1 && n <= 3 && vsc.currentView !== n - 1) {
				scViewSyncing = true
				try {
					vsc.currentView = n - 1
				} finally {
					scViewSyncing = false
				}
			}
		}
		return scViewApply(scViewOf(n))
	}
	function scViewReset() {
		const c = PlanckGUI.views.performanceViewController
		const vsc = c && c.viewStateController
		if (scIsPlayerBoard) {
			if (vsc) vsc.resetToDefault(vsc.currentView)
			return
		}
		if (scViews[String(scViewActive)]) {
			const v = Object.assign({}, scViews)
			delete v[String(scViewActive)]
			scViews = v
			scViewStore()
		}
		scViewApplySlot(scViewActive)
	}
	function scViewStore() {
		const x = new XMLHttpRequest()
		x.open("POST", "http://127.0.0.1:8080/v1/enginex/views")
		x.send(JSON.stringify({active: scViewActive, views: scViews}))
	}
	function scViewSave() {
		const s = scViewSnapshot()
		if (!s) return
		const v = Object.assign({}, scViews)
		v[String(scViewActive)] = s
		scViews = v
		scViewLast = JSON.stringify(s)
		scViewStore()
	}
	function scViewSelect(n) {
		if (n === scViewActive) return
		scViewActive = n
		scViewApplySlot(n)
		scViewStore()
	}
	Timer {
		interval: 2000; repeat: true; running: true
		onTriggered: {
			if (!root.scUiLoaded) return
			if (!root.scViewsRead) {
				root.scViewsRead = true
				const x = new XMLHttpRequest()
				x.open("GET", "http://127.0.0.1:8080/v1/enginex/views")
				x.onreadystatechange = function() {
					if (x.readyState !== 4) return
					try {
						const v = JSON.parse(x.responseText)
						if (v.active >= 1 && v.active <= 5) root.scViewActive = v.active
						root.scViews = v.views || {}
					} catch (err) {
						root.scViewsRead = x.status === 200 // retry when stream-sync was not up
					}
				}
				x.send()
				return
			}
			if (!root.scViewReady) {
				if (root.scFourDeckRole !== "") {
					const lb = Planck.getProperty("/GUI/ShowLayerB")
					if (!lb || !lb.translator) return
					if (!lb.translator.state) lb.translator.state = true
				}
				root.scViewReady = root.scViewApplySlot(root.scViewActive)
				return
			}
			if (root.scPairedDirty) root.scPairedDirty = !root.scPairedApplyLayout() // #201: after a saved view
			root.scViewCheck(Date.now())
		}
	}
	// Autosave compares a snapshot of the view (setting names, Engine and EngineX
	// switches, JSON) with the last one: ~230 V4 allocations, every 2 s. Take it
	// only after a change signal, plus every 30 s should one be missed.
	property bool scViewDirty: true
	property bool scViewHooked: false
	property real scViewCheckAt: 0
	function scViewMark() { scViewDirty = true }
	onScWaveChanged: scViewDirty = true
	onScUIScaleChanged: scViewDirty = true
	onScTracklistWaveformChanged: scViewDirty = true
	onScDualColumnChanged: scViewDirty = true
	onScCueCountdownChanged: scViewDirty = true
	onScBeatJumpPadsChanged: scViewDirty = true
	onScSwapLoopOrderChanged: scViewDirty = true
	function scViewHook() {
		const m = scViewControls()
		if (!m) return
		for (const k in m) if (m[k] && m[k].settingChanged) m[k].settingChanged.connect(root.scViewMark)
		for (const path of ["/GUI/PadsViewEnabled", "/GUI/FxViewEnabled"]) {
			const p = Planck.getProperty(path)
			if (p && p.translator && p.translator.stateChanged) p.translator.stateChanged.connect(root.scViewMark)
		}
		const c = PlanckGUI.views.performanceViewController
		if (c.libraryView && c.libraryView.visibleSettingValueChanged) c.libraryView.visibleSettingValueChanged.connect(root.scViewMark)
		if (c.deckController && c.deckController.albumArtVisibleChanged) c.deckController.albumArtVisibleChanged.connect(root.scViewMark)
		scViewHooked = true
	}
	function scViewCheck(now) {
		if (now < scViewQuiet) return
		if (!scViewHooked) scViewHook()
		if (!scViewDirty && now - scViewCheckAt < 30000) return
		scViewDirty = false; scViewCheckAt = now
		const s = scViewSnapshot()
		const j = s ? JSON.stringify(s) : ""
		if (!j) return
		if (scViewLast === "") scViewLast = j // what the applied view settled to
		else if (j !== scViewLast) scViewSave()
	}
	// #49 shadow decks: post this player's decks for the other EngineX player and
	// drive the decks it does not play from GET /v1/enginex/shadow (a CDJ or the
	// other player); the hook keeps them silent. Units measured on a JP07:
	// TrackPosition/TrackLength are track samples, Speed is the fader (0.5 = 0 %,
	// 0..1 = the SpeedRange), Play is the play state. A seek flushes Engine's
	// decoder and waveform, and every fader write re-tunes the time stretcher, so
	// a playing shadow deck only takes the source's pitch and runs on its own audio
	// clock (crystals agree to ~20 ppm).
	// Latency: the sender samples its decks every 40 ms and posts at once on an
	// edge (play, CUE, a jump, pitch, track), else every 500 ms; its Go pushes the
	// post over UDP and the receiver's Go wakes the long poll below. The receiver
	// applies a play or stop edge on the first update, never behind a lock.
	property var scShadowAt: ({})
	property var scShadowPrev: ({}) // two reusable buffers per own deck
	property real scShadowPostAt: 0
	property real scShadowPollAt: 0
	property real scShadowVer: 0
	property int scShadowGen: 0
	// Planck.getProperty is a C++ lookup; the shadow code runs it thousands of times a second.
	property var scPropCache: ({})
	function scTr(path) {
		let t = scPropCache[path]
		if (t === undefined) {
			const p = Planck.getProperty(path)
			t = p ? p.translator : null
			if (t) scPropCache[path] = t
		}
		return t
	}
	// #151: CDJ-style BARS.BEATS countdown to the next hot cue ahead of the playhead, driven by Engine's own beat. Per deck:
	//   scCueTable<d>  the deck's hot cues (position, label, colour) and its resolved Engine properties: a binding on the track and its
	//                  cues only, so it is worked out once per load or edit. null (switched off, no track, no hot cue, a shadow
	//                  deck): nothing below is connected.
	//   scCueStep(d)   runs on each notification of Engine's beat counter: two reads and a few compares, no lookup, no allocation.
	//   scCueInfo<d>   the count, worked out when a step says it can have changed (once per beat): scCueShown<d>, one object per deck
	//                  for good, or null. A new count writes its fields, so a view that is shown re-evaluates the text that changed
	//                  and nothing else; a hidden view is not bound to it at all.
	// No Timer and no binding on the playhead: the count runs in change handlers, which subscribe to nothing they read.
	property int scCueProbe: 0
	function scProbeCueClocks() {
		if (!root.scCueCountdown) return
		// Reuse the existing settings poll to retry decks absent at startup (only their table bindings read scCueProbe).
		// Once every deck is found this does nothing; no extra polling Timer.
		for (let d = 1; d <= 4; d++)
			if (!scCuePropCache[d]) { root.scCueProbe = (root.scCueProbe + 1) & 0xffff; return }
	}
	property var scCuePropCache: ({})
	function scCueProps(d) {
		if (scCuePropCache[d]) return scCuePropCache[d]
		// Not there yet (Engine has not built the deck, or the model has no such deck): the settings poll asks again.
		void root.scCueProbe
		const prefix = "/Engine/Deck" + d
		const t = p => root.scTr(prefix + p)
		const loaded = t("/Track/SongLoaded")
		if (!loaded) return null
		const p = {prefix: prefix, loaded: loaded, position: t("/Track/TrackPosition"), sampleRate: t("/Track/SampleRate"), bpm: t("/OriginalBPM"), trackBpm: t("/Track/CurrentBPM"),
			beat: t("/BeatNumber"), play: t("/PlayState"), cues: []}
		for (let i = 1; i <= 8; i++) {
			const key = "/Track/QuickCue" + i
			p.cues.push({exists: t(key + "Exists"), position: t(key + "Position"), name: t(key + "Name"), color: t(key + "Color")})
		}
		if (!p.position || !p.cues.every(c => c.exists && c.position && c.name && c.color)) return null
		scCuePropCache[d] = p
		return p
	}
	function scCueTableOf(d) {
		if (!root.scCueCountdown || scShadowVisible(d)) return null
		const p = scCueProps(d)
		if (!p || !p.loaded.state) return null
		// Optional translators absent when the deck was first looked up: asked again per table, so at every track load (this binding
		// reads SongLoaded) and cue edit, never per beat.
		if (!p.beat) p.beat = root.scTr(p.prefix + "/BeatNumber")
		if (!p.play) p.play = root.scTr(p.prefix + "/PlayState")
		// The tempo at the playhead moves only at a tempo change of the grid: read here, a tempo edit under a resting playhead counts at once.
		if (p.bpm) void p.bpm.unnormalized
		const t = {d: d, p: p, sr: p.sampleRate ? p.sampleRate.value || 44100 : 44100, pos: [], label: [], color: []}
		for (let i = 0; i < 8; i++) {
			const cue = p.cues[i]
			if (!cue.exists.state) continue
			t.pos.push(cue.position.value)
			t.label.push((cue.name.string || "").slice(0, 32)); t.color.push(String(cue.color.color || "#26a6ff"))
		}
		return t.pos.length ? t : null
	}
	readonly property var scCueTable1: root.scCueTableOf(1)
	readonly property var scCueTable2: root.scCueTableOf(2)
	readonly property var scCueTable3: root.scCueTableOf(3)
	readonly property var scCueTable4: root.scCueTableOf(4)
	// Typed: writing the object it already holds notifies nobody (a var property notifies on every write).
	property QtObject scCueInfo1: null
	property QtObject scCueInfo2: null
	property QtObject scCueInfo3: null
	property QtObject scCueInfo4: null
	QtObject { id: scCueShown1; property string text; property string label; property string color; property bool urgent }
	QtObject { id: scCueShown2; property string text; property string label; property string color; property bool urgent }
	QtObject { id: scCueShown3; property string text; property string label; property string color; property bool urgent }
	QtObject { id: scCueShown4; property string text; property string label; property string color; property bool urgent }
	// Bit d: deck d has hot cues but no beat position (no grid), where Engine's beat counter is silent.
	property int scCueNoBeat: 0
	onScCueTable1Changed: scCueStep(1)
	onScCueTable2Changed: scCueStep(2)
	onScCueTable3Changed: scCueStep(3)
	onScCueTable4Changed: scCueStep(4)
	// Engine's beat counter: BeatNumber, the playhead's place in the bar (below 0 without a beat position). It notifies while the
	// playhead moves, PlayState or not (CUE preview, scratch).
	Connections { target: root.scCueTable1 ? root.scCueTable1.p.beat : null; function onUnnormalizedChanged() { root.scCueStep(1) } }
	Connections { target: root.scCueTable2 ? root.scCueTable2.p.beat : null; function onUnnormalizedChanged() { root.scCueStep(2) } }
	Connections { target: root.scCueTable3 ? root.scCueTable3.p.beat : null; function onUnnormalizedChanged() { root.scCueStep(3) } }
	Connections { target: root.scCueTable4 ? root.scCueTable4.p.beat : null; function onUnnormalizedChanged() { root.scCueStep(4) } }
	// The playhead itself is watched only where the beat counter cannot tell: on a deck that is not playing (a seek or a jump of
	// whole bars at rest leaves BeatNumber as it was) and on one without a beat position. A playing deck with a grid is not connected.
	function scCueWatch(t, noBeat) { return t && (noBeat || !(t.p.play && t.p.play.state)) ? t.p.position : null }
	Connections { target: root.scCueWatch(root.scCueTable1, root.scCueNoBeat & 2); function onUnnormalizedChanged() { root.scCueStep(1) } }
	Connections { target: root.scCueWatch(root.scCueTable2, root.scCueNoBeat & 4); function onUnnormalizedChanged() { root.scCueStep(2) } }
	Connections { target: root.scCueWatch(root.scCueTable3, root.scCueNoBeat & 8); function onUnnormalizedChanged() { root.scCueStep(3) } }
	Connections { target: root.scCueWatch(root.scCueTable4, root.scCueNoBeat & 16); function onUnnormalizedChanged() { root.scCueStep(4) } }
	// The playhead the count reads: Engine's, or on a paused copy the source's line with BeatNumber (the place in the bar)
	// carried there along the grid from Engine's last whole pair. Engine sends TrackPosition and BeatNumber as two
	// notifications: a pair is whole once both moved (a seek of whole bars keeps BeatNumber; the old pair stays on the grid).
	function scCuePlayhead(t) {
		const p = t.p, pos = p.position.unnormalized || 0, beat = p.beat ? p.beat.unnormalized : -1, f = scCueFeedLine(t.d)
		if (!t.pair || (pos !== t.pair.pos && beat !== t.pair.beat)) t.pair = {pos: pos, beat: beat}
		if (!f) return {pos: pos, beat: beat}
		const bpm = p.bpm ? p.bpm.unnormalized : 0, a = t.pair
		return {pos: f.pos, beat: a.beat >= 0 && bpm > 0 ? ((a.beat + (f.pos - a.pos) * bpm / (t.sr * 60)) % 4 + 4) % 4 : a.beat}
	}
	// Every notification lands here. The count can only have changed if the playhead is on another beat (or came to stand on the
	// line), passed a hot cue (hi / lo), jumped (more than two beats since the last notification: a jump of whole bars keeps
	// BeatNumber), or the grid moved under it (its beat no longer advances with its position: Beat Grid Edit). Anything else
	// returns here; CUE preview, scratch, reverse, loops and seeks all come through this.
	function scCueStep(d) {
		const t = d === 1 ? scCueTable1 : d === 2 ? scCueTable2 : d === 3 ? scCueTable3 : scCueTable4
		if (t) {
			const ph = scCuePlayhead(t), n = ph.beat, pos = ph.pos, f = Math.floor(n)
			let same = (n >= 0 ? 2 * f + (n > f ? 1 : 0) : -1) === t.k && pos < t.hi && pos > t.lo && Math.abs(pos - t.at) <= t.jump
			if (same && n >= 0) { const e = (pos - t.countAt) * t.perSample - (n - t.countBeat); same = Math.abs(e - 4 * Math.round(e / 4)) < t.margin }
			t.at = pos
			if (same) return
		}
		const info = scCueCount(t, d === 1 ? scCueShown1 : d === 2 ? scCueShown2 : d === 3 ? scCueShown3 : scCueShown4), bit = 1 << d
		if (((scCueNoBeat & bit) !== 0) !== (!!t && t.k === -1)) scCueNoBeat ^= bit
		if (d === 1) scCueInfo1 = info; else if (d === 2) scCueInfo2 = info; else if (d === 3) scCueInfo3 = info; else scCueInfo4 = info
	}
	function scCueTickFor(d) {
		// A resting shadow deck's countdown does not move: no clock dependency. A local deck has no tick: its views read scCueInfo<d>.
		return scShadowVisible(d) && scShadowDisplay[d] && scShadowDisplay[d].playing && !scShadowDisplay[d].stale ? scShadowFrame : 0
	}
	// The shadow countdown's beats left: the cue counts as sitting on its nearest line; one ahead whose line is behind counts 0.
	function scCueBeatsLeft(posBeat, cueBeat) { return Math.max(0, Math.round(cueBeat) - posBeat) }
	// Same object while text/label/color/urgent are unchanged, so bindings do not re-layout every tick.
	property var scCueInfoCache: ({})
	// The views (every layout variant) of a shadow frame evaluate on the same edge and share one count per deck and frame.
	property var scCueInfoMemo: ({})
	function scNextCueInfo(d, tick) {
		// A local deck: the count its last step left. Nothing is worked out per view.
		if (!scShadowVisible(d)) return d === 1 ? scCueInfo1 : d === 2 ? scCueInfo2 : d === 3 ? scCueInfo3 : scCueInfo4
		const memo = scCueInfoMemo[d], now = Date.now(), edge = typeof tick === "number" && tick > 0
		if (edge && memo && memo.tick === tick && now - memo.at < 50) return memo.info
		const info = scNextCueCompute(d)
		if (edge) {
			if (memo) { memo.tick = tick; memo.info = info; memo.at = now } else scCueInfoMemo[d] = {tick: tick, info: info, at: now}
		}
		return info
	}
	function scNextCueCompute(d) {
		if (!scShadowVisible(d)) return scCueCount(d === 1 ? scCueTable1 : d === 2 ? scCueTable2 : d === 3 ? scCueTable3 : scCueTable4)
		const info = scShadowNextCue(d)
		if (!info) { delete scCueInfoCache[d]; return null }
		const c = scCueInfoCache[d]
		if (c && c.text === info.text && c.label === info.label && c.color === info.color && c.urgent === info.urgent) return c
		scCueInfoCache[d] = info
		return info
	}
	// "bars.beat" for a whole number of beats, built once each.
	property var scCueTexts: []
	// #151: the beats left to the next hot cue, counted on Engine's beat grid: the lines between the playhead's beat (Engine's
	// BeatNumber, its place in the bar) and the cue's nearest line, so the count steps exactly where Engine's beat does and a cue
	// set off the grid counts on its line. Engine's QML has no beat index for a cue (Track/FirstDownbeatSamplePosition reads
	// undefined on 5.3.0), so the cue's line is its distance from the playhead in beats of the tempo at the playhead.
	// shortcut: a later tempo segment's cue is counted with the playhead segment's tempo, exact once the playhead is in that segment.
	// Left in t for the next steps: the beat counted on (k: twice the beat in the bar, + 1 past its line: a deck resting on a line
	// counts one beat more than one just past it; -1 no beat position), the playhead (at), where another hot cue becomes the next
	// one (lo, hi), two beats of samples (jump) and how far the grid may move under the playhead before a line changes (margin).
	// The answer goes into shown (the deck's scCueShown<d>; without one, a new object).
	function scCueCount(t, shown) {
		if (!t) return null
		const p = t.p, sr = t.sr
		const ph = scCuePlayhead(t), pos = ph.pos
		const bpm = (p.bpm ? p.bpm.unnormalized : 0) || (p.trackBpm ? p.trackBpm.unnormalized : 0) || 0
		const beat = ph.beat, line = Math.floor(beat)
		let best = -1, bestPos = Infinity, last = -Infinity
		for (let i = 0; i < t.pos.length; i++) {
			const cp = t.pos[i]
			if (!(cp > pos + sr * 0.05)) { if (cp > last) last = cp }
			else if (cp < bestPos) { best = i; bestPos = cp }
		}
		t.k = beat >= 0 ? 2 * line + (beat > line ? 1 : 0) : -1; t.at = t.countAt = pos; t.countBeat = beat
		t.hi = bestPos - sr * 0.05; t.lo = last - sr * 0.05
		t.perSample = bpm / (sr * 60); t.jump = bpm > 0 ? 2 / t.perSample : Infinity; t.margin = Infinity
		if (best < 0 || !(bpm > 0)) return null
		let totalBeats = (bestPos - pos) * t.perSample
		if (beat >= 0) {
			const f = beat - line, lines = Math.round(f + totalBeats)
			t.margin = 0.5 - Math.abs(f + totalBeats - lines)
			totalBeats = Math.max(0, lines - f)
		}
		const n = Math.floor(totalBeats)
		// No beat position (no grid): the count is a distance, and the next step is where it crosses a whole beat.
		if (!(beat >= 0)) { t.hi = Math.min(t.hi, pos + (totalBeats - n) / t.perSample); t.lo = Math.max(t.lo, pos - (n + 1 - totalBeats) / t.perSample) }
		if (!(totalBeats <= 2048)) return null
		const text = scCueTexts[n] || (scCueTexts[n] = Math.floor(n / 4) + "." + (n % 4 + 1))
		const o = shown || {}
		o.text = text; o.label = t.label[best]; o.color = t.color[best]; o.urgent = n < 16
		return o
	}
	property var scShadowCueCache: ({})
	// #209: lightweight local deck beat clock when 4-deck shadow mode is off.
	// Active only while stream-sync reports deckClock=true; zero work otherwise.
	property bool scDeckClock: false
	property var scDeckClockRequest: null
	property var scDeckClockProps: ({})
	property var scDeckClockProbeAt: ({})
	property var scDeckClockPrevPos: ({})
	property var scDeckClockPrevCue: ({})
	property var scDeckClockPrevLoaded: ({})
	property var scDeckClockPrevLen: ({})
	property var scDeckClockOut: []
	property real scDeckClockPostAt: 0
	property string scDeckClockSig: ""
	Timer {
		id: scDeckClockTimer
		interval: 100; repeat: true
		running: root.scDeckClock && root.scFourDeckRole === ""
		onTriggered: root.scDeckClockTick()
	}
	function scDeckClockDeckProps(d, now) {
		let g = scDeckClockProps[d]
		if (g) return g
		if (now - (scDeckClockProbeAt[d] || 0) < 3000) return null
		scDeckClockProbeAt[d] = now
		const play = root.scTr("/Engine/Deck" + d + "/PlayState")
		if (!play) return null
		const prefix = "/Engine/Deck" + d
		g = {
			play: play,
			loaded: root.scTr(prefix + "/Track/SongLoaded") || scShadowEmptyObject,
			length: root.scTr(prefix + "/Track/TrackLength") || scShadowEmptyObject,
			cueLED: root.scTr(prefix + "/Track/CueLEDState") || scShadowEmptyObject,
			master: root.scTr(prefix + "/DeckIsMaster") || scShadowEmptyObject,
			original: root.scTr(prefix + "/OriginalBPM") || scShadowEmptyObject,
			current: root.scTr(prefix + "/CurrentBPM") || scShadowEmptyObject,
			beat: root.scTr(prefix + "/BeatNumber") || scShadowEmptyObject,
			position: root.scTr(prefix + "/Track/TrackPosition") || scShadowEmptyObject,
			rate: root.scTr(prefix + "/Track/SampleRate") || scShadowEmptyObject
		}
		scDeckClockProps[d] = g
		return g
	}
	function scDeckClockTick() {
		const now = Date.now()
		let x = scDeckClockRequest
		if (!x) { x = new XMLHttpRequest(); scDeckClockRequest = x }
		if (x.readyState > 0 && x.readyState < 4) {
			if (now - scDeckClockPostAt < 2000) return
			x.abort()
		}
		const out = scDeckClockOut
		let count = 0, anyPlaying = false
		let sig = ""
		for (let d = 1; d <= 4; d++) {
			const g = scDeckClockDeckProps(d, now)
			if (!g) continue
			const ps = !!g.play.state
			const loaded = !!g.loaded.state
			const trackLen = loaded ? (g.length.unnormalized || 0) : 0
			const sameTrack = loaded && scDeckClockPrevLoaded[d] === true && scDeckClockPrevLen[d] === trackLen
			const sr = g.rate.value || 0
			const posMs = loaded && sr > 0 ? (g.position.unnormalized || 0) / sr * 1000 : 0
			const prevPos = scDeckClockPrevPos[d]
			const prevCue = !!scDeckClockPrevCue[d]
			const cue = !ps && sameTrack && !!g.cueLED.state && prevPos !== undefined && (posMs > prevPos + 0.5 || prevCue)
			scDeckClockPrevLoaded[d] = loaded
			scDeckClockPrevLen[d] = trackLen
			scDeckClockPrevPos[d] = posMs
			scDeckClockPrevCue[d] = cue
			const playing = ps || cue
			if (playing) anyPlaying = true
			const master = !!g.master.state
			const bpm = g.original.unnormalized || 0
			const currentBpm = g.current.unnormalized || 0
			const beat = g.beat.unnormalized || 0
			const o = out[count] || (out[count] = {})
			o.deck = d; o.playing = playing; o.cue = cue; o.master = master; o.lead = master
			o.bpm = bpm; o.currentBpm = currentBpm; o.beat = beat; o.positionMs = posMs; o.at = now
			count++
			sig += d + ":" + (playing ? 1 : 0) + ":" + (master ? 1 : 0) + ":" + Math.round(currentBpm * 100) + ":" + Math.round(beat * 1000) + ";"
		}
		out.length = count
		const rate = anyPlaying ? 100 : 500
		if (scDeckClockTimer.interval !== rate) scDeckClockTimer.interval = rate
		if (!anyPlaying && sig === scDeckClockSig && now - scDeckClockPostAt < 1000) return
		scDeckClockSig = sig
		scDeckClockPostAt = now
		x.open("POST", "http://127.0.0.1:8080/v1/enginex/clock")
		x.send(JSON.stringify(out))
	}
	// 25 Hz around every edge and a CUE preview, 12.5 Hz in steady playback (the
	// sender posts the filtered line twice a second anyway), 5 Hz while all own
	// decks rest. Each tick reads ~20 Engine properties, and every read allocates
	// on V4's heap: at 25 Hz this was a third of the idle allocation (GC trigger).
	// Play and CUE presses wake it at once.
	Timer {
		id: scShadowTickTimer
		interval: 40; repeat: true
		running: root.scFourDeckRole !== ""
		onTriggered: root.scShadowTick()
	}
	property real scShadowBusyAt: 0
	property bool scShadowRoleDirty: true
	onScFourDeckRoleChanged: scShadowRoleDirty = true
	function scShadowWake() {
		scShadowBusyAt = Date.now()
		if (scShadowTickTimer.interval !== 40) scShadowTickTimer.interval = 40
	}
	Timer {
		id: scShadowPollTimer
		onTriggered: if (root.scFourDeckRole !== "") root.scShadowPoll()
	}
	property bool scShadowCdjMaster: false // a CDJ on a shadow deck holds master
	// Engine Link hands master to a deck that still plays when the master stops, and
	// a copy plays on for the update's trip: it is left holding master. A copy is
	// never master: a real deck is, as on stock (where a stopped master keeps it).
	property int scShadowLead: 0 // our copy that holds master, told to the peer (shadowMaster)
	property int scShadowPeerLead: 0 // our deck whose copy on the peer holds master
	property bool scShadowPeerPlaying: false
	property real scShadowMasterAt: 0
	// The real deck that plays takes master, the copy's own first; none plays: the copy's.
	function scShadowMasterBack(mine, now) {
		if (now < scShadowMasterAt || (!scShadowLead && mine.indexOf(scShadowPeerLead) < 0)) return
		let playing = 0
		for (let n = 0; n < mine.length; n++) if (scShadowPrev[mine[n]].ps) { playing = mine[n]; break }
		const n = scShadowPeerLead, p = scShadowPrev[n]
		const want = scShadowLead ? (scShadowProperties(scShadowLead).play.state ? 0 : playing) : p.ps ? n : playing || (scShadowPeerPlaying || !p.loaded ? 0 : n)
		if (!want || scShadowPrev[want].master) return
		scPress("/Engine/Deck" + want + "/RequestMaster")
		scShadowMasterAt = now + 800
	}
	// Engine's buttons (RequestMaster, Sync, UnSync) act on false -> true and only
	// see the value between event-loop turns: release, press, release, 120 ms
	// apart. /Engine/DeckN/Play is not one of them: it is the play state itself
	// (true plays, false pauses), so it is written, not pressed.
	property var scPressQueue: []
	// unload: a press for a shadow slot Engine still holds while it is being unloaded (its source or Shadow
	// Deck Mode moved it to the display renderer): it goes through although the display now draws the slot.
	function scPress(path, unload) {
		const remote = /^[/]Engine[/]Deck([1-4])[/]/.exec(path)
		if (!unload && remote && ((scShadowEngineMask >> Number(remote[1])) & 1) === 0 && scShadowVisible(Number(remote[1]))) return
		scPressQueue = scPressQueue.concat([{path: path, step: 0, unload: !!unload}])
		scPressTimer.restart()
	}
	Timer {
		id: scPressTimer
		interval: 120
		onTriggered: {
			const next = []
			for (const e of root.scPressQueue) {
				const remote = /^[/]Engine[/]Deck([1-4])[/]/.exec(e.path)
				if (!e.unload && remote && ((root.scShadowEngineMask >> Number(remote[1])) & 1) === 0 && root.scShadowVisible(Number(remote[1]))) continue
				const t = root.scTr(e.path)
				if (!t) continue
				root.scPressWrite(t, e.path, e.step === 1)
				if (e.step < 2) next.push({path: e.path, step: e.step + 1, unload: e.unload})
			}
			root.scPressQueue = next
			if (next.length) restart()
		}
	}
	// #217: MASTER pressed on a deck that is Engine's master already changes nothing
	// in Engine, yet on a console it is how the DJ takes the Pro DJ Link master back
	// from a CDJ (stream-sync asks for it again). RequestMaster is an Action: its
	// state never reads true and stateChanged stays silent, Engine counts the presses
	// in stateTrueCount (stock ActionTranslatorStateChangeNotifier reads it too).
	// The presses we make ourselves do not count.
	property var scMasterOwn: [0, 0, 0, 0, 0]
	function scPressWrite(t, path, on) {
		const before = t.stateTrueCount
		t.state = on
		const m = /^[/]Engine[/]Deck([1-4])[/]RequestMaster$/.exec(path)
		if (m) scMasterOwn[Number(m[1])] += (t.stateTrueCount - before) || 0
	}
	function scMasterPresses(d, t) { return (t.stateTrueCount || 0) - scMasterOwn[d] }
	// Reuse the sampling buffers, translators and HTTP object after warm-up.
	readonly property var scShadowEmptyArray: []
	readonly property var scShadowEmptyObject: ({})
	readonly property var scShadowDecks: [1, 2, 3, 4]
	property string scShadowMineRole: "?"
	property var scShadowMine: []
	property var scShadowSampleSpare: ({})
	property var scShadowDeckProperties: ({})
	property var scShadowOwn: []
	property var scShadowPostRequest: null
	property var scShadowPollRequest: null
	property string scShadowResponseVersion: ""
	property bool scShadowIdle: false
	readonly property var scShadowLinePaths: ["/Engine/Mixer/Channel1/Line", "/Engine/Mixer/Channel2/Line", "/Engine/Mixer/Channel3/Line", "/Engine/Mixer/Channel4/Line"]
	property bool scShadowPostPending: false
	property string scShadowLinkId: ""
	property var scShadowSent: [] // per own deck: what the newest full post told the peer
	property real scShadowFullAt: 0
	property bool scShadowPostFull: true
	property real scShadowLinkAt: -Infinity
	// The stock phase meter controller of deck d, what this deck's header draws (null before Engine builds it).
	function scPhaseMeterOf(d) {
		return typeof PlanckGUI !== "undefined" && PlanckGUI && PlanckGUI.views && PlanckGUI.views.getPhaseMeter ? PlanckGUI.views.getPhaseMeter(d - 1) : null
	}
	property var scShadowTextAt: ({})
	function scShadowProperties(d) {
		let p = scShadowDeckProperties[d]
		if (p) return p
		p = {}
		const prefix = "/Engine/Deck" + d
		for (const pair of [["rate", "/Track/SampleRate"], ["shown", "/SpeedState"], ["original", "/OriginalBPM"],
			["current", "/CurrentBPM"], ["play", "/PlayState"], ["position", "/Track/TrackPosition"],
			["loaded", "/Track/SongLoaded"], ["uri", "/Track/TrackUri"], ["net", "/Track/TrackNetworkPath"],
			["cueLED", "/Track/CueLEDState"], ["master", "/DeckIsMaster"], ["sync", "/SyncMode"],
			["beat", "/BeatNumber"], ["cuePosition", "/Track/CuePosition"], ["title", "/Track/SongName"],
			["trackName", "/Track/TrackName"], ["artist", "/Track/ArtistName"], ["length", "/Track/TrackLength"],
			["range", "/SpeedRange"], ["keylock", "/Track/KeyLock"], ["currentKey", "/Track/CurrentKey"],
			["loop", "/Track/LoopEnableState"], ["keyOffset", "/Track/KeyOffset"], ["stemmed", "/Track/Stemmed"],
			["loopIn", "/Track/CurrentLoopInPosition"], ["loopOut", "/Track/CurrentLoopOutPosition"],
			["slip", "/Track/SlipModeActive"], ["slipPosition", "/Track/SlipModePosition"], ["requestMaster", "/RequestMaster"],
			["touch", "/ExternalScratchWheelTouch"], ["platterTouch", "/PlatterUserAction"]])
			p[pair[0]] = root.scTr(prefix + pair[1]) || scShadowEmptyObject
		p.cues = []
		for (let i = 1; i <= 8; i++) {
			const q = prefix + "/Track/QuickCue" + i
			p.cues.push({exists: root.scTr(q + "Exists") || scShadowEmptyObject,
				position: root.scTr(q + "Position") || scShadowEmptyObject, name: root.scTr(q + "Name") || scShadowEmptyObject,
				color: root.scTr(q + "Color") || scShadowEmptyObject})
		}
		// Rare signals: a play or CUE press, or a hand on the platter, restores the 25 Hz sampling at once
		// (at the 5 Hz of a resting deck a scratch began up to 200 ms late on the other player: measured).
		for (const t of [p.play, p.cueLED, p.touch, p.platterTouch]) if (t.stateChanged) t.stateChanged.connect(root.scShadowWake)
		scShadowDeckProperties[d] = p
		return p
	}
	function scShadowTick() {
		const now = Date.now()
		if (now - scShadowPollAt > 3000) scShadowPoll()
		scShadowLine(now)
		scShadowLandingTick(now)
		if (scShadowRoleDirty) {
			scShadowRoleDirty = false
			scShadowMineRole = scFourDeckRole
			scShadowMine = scFourDeckRole.split("").map(c => parseInt(c))
			scShadowOwn.length = scShadowMine.length
		}
		const mine = scShadowMine
		let edge = scShadowPostPending, busy = false, moving = false, anyScratch = false
		for (let n = 0; n < mine.length; n++) {
			const d = mine[n], g = scShadowProperties(d), p = scShadowPrev[d]
			const s = scShadowSampleSpare[d] || {}
			const sr = g.rate.value
			const ob = g.original.unnormalized || 0, cb = g.current.unnormalized || 0
			// 25 Hz: every .string read allocates a JS string (and counts toward V4's
			// GC trigger). Re-read the strings only when they can have changed.
			if (p && p.bpm === ob && p.currentBpm === cb && now - p.pitchAt < 1000) { s.pitch = p.pitch; s.pitchAt = p.pitchAt }
			else {
				const shown = parseFloat(g.shown.string) || 0
				const exact = ob > 0 && cb > 0 ? Math.round(((cb / ob - 1) * 100) * 100) / 100 : NaN
				// SpeedState is capped at +/-100 even when native Sync runs faster.
				s.pitch = Math.abs(exact - shown) < 0.15 || (shown === 100 && exact > 100) ? exact : shown; s.pitchAt = now
			}
			s.ps = !!g.play.state
			s.posMs = sr > 0 ? g.position.unnormalized / sr * 1000 : 0
			s.rawPos = s.posMs
			s.bpm = ob; s.currentBpm = cb; s.at = now; s.jumps = p ? p.jumps : 0
			s.loaded = !!g.loaded.state
			if (p && p.loaded === s.loaded && now - p.netAt < 500) { s.net = p.net; s.netAt = p.netAt }
			else { s.net = s.loaded ? g.uri.string || g.net.string || "" : ""; s.netAt = now }
			const touch = !!(g.touch.state || g.platterTouch.state)
			s.cue = !s.ps && !touch && !!g.cueLED.state && !!p && s.net === p.net && (s.posMs > p.posMs + 0.5 || p.cue)
			s.playing = s.ps || s.cue
			s.master = !!g.master.state
			s.loop = !!g.loop.state
			s.rawBackTicks = !s.loop && p && p.ps && s.net === p.net && now - p.at <= 150 && s.rawPos < p.rawPos - 1 ? (p.rawBackTicks || 0) + 1 : 0
			s.pausedMoveTicks = !s.loop && p && !s.ps && !p.ps && s.net === p.net && !s.cue && now - p.at <= 150 && Math.abs(s.rawPos - p.rawPos) > 1 ? (p.pausedMoveTicks || 0) + 1 : 0
			if (p && p.bpm === ob && p.currentBpm === cb && now - p.syncAt < 200) { s.sync = p.sync; s.syncAt = p.syncAt; s.range = p.range; s.rangeIndex = p.rangeIndex; s.keylock = p.keylock }
			else {
				s.sync = (g.sync.string || "Off") !== "Off"; s.syncAt = now; s.keylock = !!g.keylock.state
				// .string allocates: the range is read again only when its index moved.
				s.rangeIndex = g.range.index
				s.range = p && p.rangeIndex === s.rangeIndex ? p.range : parseFloat(g.range.string) || 0
			}
			const jumpThreshold = s.sync && p && p.playing ? 40 * Math.max(1, 1 + s.pitch / 100) : (p && p.playing ? 180 : 5)
			const rawDelta = p ? Math.abs(s.rawPos - (p.posMs + (p.playing ? (now - p.at) * (1 + p.pitch / 100) : 0))) : 0
			// Loop Roll also enables the stock loop state. Physical touch still wins.
			const motionScratch = !s.loop && p && s.net === p.net && now - p.at <= 150 && rawDelta <= jumpThreshold && (s.ps ? (p.ps && (s.rawPos < p.rawPos - 45 || s.rawBackTicks >= 2)) : (s.pausedMoveTicks >= 2))
			s.scratch = s.loaded && (touch || !!motionScratch)
			if (p && s.scratch !== !!p.scratch) edge = true
			const syncChange = p && s.sync && (!p.sync || Math.abs(s.pitch - p.pitch) > 0.02)
			s.syncUntil = !s.sync ? 0 : syncChange ? now + 2000 : p ? p.syncUntil || 0 : 0
			const syncMoving = s.ps && now < s.syncUntil
			const freshRaw = p && s.rawPos - p.rawPos > (now - p.at) * (1 + s.pitch / 100) * 0.5
			s.rawStillAt = freshRaw || !p || s.ps !== p.ps || s.net !== p.net ? undefined :
				isFinite(p.rawStillAt) ? p.rawStillAt : now
			if (syncChange) {
				// Keep the measured audio-block bias, not the old phase line.
				const bias = isFinite(p.env) && isFinite(p.avg) ? p.env - p.avg : 0
				s.syncBias = Math.max(0, Math.min(35 * (1 + s.pitch / 100), bias))
			} else s.syncBias = p ? p.syncBias || 0 : 0
			if (p) {
				const run = p.playing && !p.scratch ? (now - p.at) * (1 + p.pitch / 100) : 0, expect = p.posMs + run
				// A late tick (GC, a busy GUI thread) can run before Engine's queued position
				// update and read the position of before the stall (zs15-b: 340 ms behind,
				// counted as a jump back and a jump forward, each a seek on the peer).
				// Nothing is known then: the deck is where its speed puts it.
				// A delayed stream can keep advancing. Once it fell outside the
				// measured native Sync pull (up to ~27%, plus one audio block),
				// keep carrying it until it catches up or a normal tick resumes.
				const block = 35 * (1 + s.pitch / 100)
				s.lateGuard = syncMoving && now - p.at > 150 && s.rawPos <
					(p.lateGuard ? expect - block : p.rawPos + run - block - run * 0.3)
				if (now - p.at > 150 && s.ps && p.ps && s.net === p.net && !p.phaseHold && !touch &&
					!(syncMoving && freshRaw && !s.lateGuard)) s.posMs = expect
				// Sync phase steps can be smaller than 180 ms. Audio-block jitter is
				// measured in wall time, so allow it to grow with the deck's rate.
				const phaseMs = 40 * Math.max(1, 1 + s.pitch / 100)
				const jumpMs = s.sync && p.playing ? phaseMs : (p.playing ? 180 : 5)
				const delta = s.posMs - expect
				const phaseFresh = s.posMs - p.phasePos > (now - p.at) * (1 + s.pitch / 100) * 0.25
				const movingPhase = syncMoving && freshRaw && !s.lateGuard && isFinite(p.phase) &&
					delta * p.phase > 0 && Math.abs(delta - p.phase) > phaseMs
				// A large constant deficit under consecutive late callbacks can
				// still be an advancing queued stream. A ramp changes that deficit;
				// a standalone step waits for the next normal callback, as before.
				const latePhase = syncMoving && now - p.at > 150 && Math.abs(delta) > phaseMs + block && !movingPhase
				s.phase = undefined
				s.phasePos = s.posMs
				// A held platter is not an indefinitely stale GUI read. After
				// 500 ms use its real position once, then keep the normal jog line
				// until playback advances again; never seek on every held tick.
				s.phaseHold = !s.scratch && s.sync && s.ps && p.ps && s.net === p.net && !freshRaw &&
					(p.phaseHold || now - s.rawStillAt >= 500)
				if (s.phaseHold) s.posMs = s.rawPos
				if (s.phaseHold) { if (!p.phaseHold) s.jumps++ }
				else if (!s.scratch && s.playing === p.playing && s.net === p.net && Math.abs(delta) > jumpMs) {
					// A short GUI stall can also leave one stale audio block. Carry
					// the old line until a small Sync step persists on the next tick;
					// its queued recovery then never becomes a backward/forward seek.
					if (s.sync && p.playing && (Math.abs(delta) <= 180 || (isFinite(p.phase) && !phaseFresh)) &&
						!movingPhase && (latePhase || !isFinite(p.phase) || Math.abs(delta - p.phase) > phaseMs || !phaseFresh)) {
						s.phase = delta; s.phaseAt = isFinite(p.phase) ? p.phaseAt : now; s.posMs = expect
					} else s.jumps++
				} else if (s.scratch && p.scratch && s.net === p.net && Math.abs(s.rawPos - p.rawPos) > 500) {
					s.jumps++
				}
				if (s.jumps !== p.jumps || s.playing !== p.playing || s.net !== p.net || Math.abs(s.pitch - p.pitch) > 0.02 || s.master !== p.master || s.sync !== p.sync || s.range !== p.range || s.keylock !== p.keylock) edge = true
				if (!s.ps && s.posMs !== p.posMs) busy = true // scrub, seek or CUE preview while paused
			}
			if (s.cue) busy = true
			if (s.ps) moving = true
			if (s.scratch) anyScratch = true
			// Engine moves TrackPosition in audio blocks: at 25 Hz a playing deck's raw
			// position is up to ~35 ms of track time behind (high pitch). With the speed
			// known, the upper envelope of position - speed * time is the newest block:
			// post that line (noise of a few ms), decaying 0.5 ms/s to follow pitch rounding.
			const speed = 1 + s.pitch / 100, raw = s.posMs - speed * now
			s.rise = false
			if (s.phaseHold || s.scratch) s.env = s.avg = raw
			else if (syncMoving) {
				// Native Sync pulls phase by changing the transport's instantaneous
				// speed for up to ~1.6 s. The nominal-pitch envelope would conceal
				// that ramp. Publish fresh progress directly during this transition;
				// stale reads still carry the preceding line and cannot seek backwards.
				const accepted = freshRaw && !s.lateGuard && !isFinite(s.phase)
				const pos = !accepted && p && p.ps && s.net === p.net ? p.posMs + (now - p.at) * (1 + p.pitch / 100) : s.rawPos
				s.avg = pos - speed * now; s.env = s.avg + s.syncBias
			}
			else if (s.ps && p && p.ps && p.net === s.net && p.pitch === s.pitch && p.sync === s.sync && p.jumps === s.jumps && isFinite(p.env)) {
				// A jog brake: the positions average ~17 ms of wall time behind the line
				// (25 at most in steady play). Further behind, the deck is slower than its
				// pitch: the line closes a fifth of the excess per tick. No step, so a late
				// position from a busy GUI thread costs a few ms, not a slip.
				s.avg = p.avg + (raw - p.avg) * 0.2
				const slow = p.env - s.avg - 25 * speed
				// One read in sixty comes 13 ms ahead of its block. Taken alone it held the line
				// up for the 26 s the decay needs, and the peer bent its copy ~12 ms ahead of
				// this deck: a lone rise lifts the line 2 ms, one the next read confirms (a jog
				// push) counts in full.
				s.rise = raw - p.env > 2
				s.env = Math.max(s.rise && !p.rise ? p.env + 2 : raw, p.env - (slow > 0 ? slow * 0.2 : 0.0005 * (now - p.at)))
			} else s.env = s.avg = raw
			s.lineMs = s.ps ? s.env + speed * now : s.posMs
			// A jog nudge moves the line off the one the peer carries on: post it at once,
			// not at the next heartbeat (25 Hz for 2 s, so the peer follows the nudge).
			const sent = scShadowSent[n]
			if (s.ps && !s.scratch && sent && sent.playing && !sent.scratch && sent.deck === d && sent.net === s.net && sent.pitch === s.pitch && sent.jumps === s.jumps &&
				Math.abs(s.lineMs - sent.positionMs - (now - sent.at) * speed) > 15) edge = true
			if ((s.scratch || (sent && sent.scratch)) && sent && sent.deck === d && sent.net === s.net &&
				(s.scratch !== !!sent.scratch || Math.abs(s.lineMs - sent.positionMs) > 6)) edge = true
			scShadowPrev[d] = s
			scShadowSampleSpare[d] = p || {}
		}
		let lead = 0
		for (let d = 1; d <= 4 && root.scPlayer && !scShadowDisplayOnly; d++) if (mine.indexOf(d) < 0 && (scShadowAt[d] || scShadowEmptyObject).link && scShadowProperties(d).master.state) lead = d
		if (lead !== scShadowLead) { scShadowLead = lead; edge = true }
		// #201: a Layer press moves the other player's paired view at once.
		const layer = root.scTr(scLayerPath(scShadowMineRole))
		const active = mine.length ? mine[layer && layer.index === 1 ? mine.length - 1 : 0] : 0
		if (active !== scShadowActiveDeck) { scShadowActiveDeck = active; edge = true }
		scShadowMasterBack(mine, now)
		// Every edge (play, CUE, jump, pitch, master, sync, track) posts at once. The
		// heartbeat only proves liveness (Go marks a peer stale after 2 s) and corrects
		// the peer's extrapolation, which runs on the exact pitch: 500 ms keeps 1.5 s of
		// margin for a busy GUI thread. Each post and the peer's reply are JS strings
		// that drive V4's GC trigger (250 ms here meant a GC every ~75-150 s of play).
		if (edge || now - scShadowPostAt >= 500) scShadowPost(mine, now, edge)
		if (edge || busy || anyScratch) scShadowBusyAt = now
		const rate = anyScratch ? 25 : now - scShadowBusyAt < 2000 ? 40 : moving ? 80 : 200
		if (scShadowTickTimer.interval !== rate) scShadowTickTimer.interval = rate
		if (scShadowDebug) scShadowDbgFlush(now)
	}
	function scShadowPost(mine, now, edge) {
		let post = scShadowPostRequest
		if (!post) {
			post = new XMLHttpRequest(); scShadowPostRequest = post
			// 409 on a ping: stream-sync restarted or our decks went stale there.
			post.onreadystatechange = function() { if (post.readyState === 4 && post.status === 409) root.scShadowPostFull = true }
		}
		if (post.readyState > 0 && post.readyState < 4) {
			scShadowPostPending = true
			if (now - scShadowPostAt < 3000) return
			post.abort()
		}
		const pNet = root.scTr("/Engine/Sync/Network/MasterStatus")
		const net = !!(pNet && pNet.state)
		let shadowLead = false, localMaster = false, lead = 0
		for (let d = 1; d <= 4; d++) {
			if (!scShadowProperties(d).master.state) continue
			if (mine.indexOf(d) < 0) shadowLead = true
			else localMaster = true
		}
		if (net && !shadowLead && !scShadowCdjMaster && !localMaster) {
			for (let i = 0; i < mine.length; i++) if (scShadowPrev[mine[i]].playing) { lead = mine[i]; break }
			if (!lead) lead = mine[0]
		}
		if (now - scShadowLinkAt >= 2000) { scShadowLinkId = (root.scTr("/Network/NetworkId") || scShadowEmptyObject).string || ""; scShadowLinkAt = now }
		const link = scShadowLinkId
		const own = scShadowOwn
		for (let n = 0; n < mine.length; n++) {
			const d = mine[n], s = scShadowPrev[d], g = scShadowProperties(d)
			let cc = scShadowCueCache[d]
			if (!cc) cc = scShadowCueCache[d] = {net: "?", at: 0, textAt: 0, rev: 0, cues: [], pool: []}
			if (cc.net !== s.net || now - cc.at >= 500) {
				// Names and colours are strings: re-read them with a new or moved cue, else every 2 s.
				const text = cc.net !== s.net || now - cc.textAt >= 2000
				let count = 0, changed = cc.net !== s.net
				for (let i = 0; s.net && i < 8; i++) {
					const q = g.cues[i]
					if (!q.exists.state) continue
					const c = cc.pool[i] || (cc.pool[i] = {})
					const pos = q.position.value
					if (text || c.i !== i + 1 || c.p !== pos || cc.cues[count] !== c) {
						const name = q.name.string || "", color = String(q.color.color || "#ffffff")
						if (name !== c.n || color !== c.c) changed = true
						c.n = name; c.c = color
					}
					if (c.i !== i + 1 || c.p !== pos || cc.cues[count] !== c) changed = true
					c.i = i + 1; c.p = pos
					cc.cues[count++] = c
				}
				if (count !== cc.cues.length) changed = true
				cc.cues.length = count; cc.net = s.net; cc.at = now
				if (text) cc.textAt = now
				if (changed) cc.rev++
			}
			const o = own[n] || (own[n] = {})
			// A track loaded over another: Engine names the file ~0.2 s before its title,
			// artist and length (o5-R2). Still the last track's within 1 s: not filled yet.
			if (o.net && s.net && o.net !== s.net) { cc.was = o.title; cc.wasBy = o.artist; cc.wasAt = now }
			const shift = g.keyOffset.unnormalized || 0 // a key shift: the key's name with it
			const fresh = o.net !== s.net || !(now - (scShadowTextAt[d] || 0) < 2000) || o.keyOffset !== shift
			o.deck = d; o.net = s.net; o.cues = s.net ? cc.cues : null; o.cuePos = s.net ? g.cuePosition.value : undefined
			o.masterPress = scMasterPresses(d, g.requestMaster)
			o.playing = s.playing; o.cue = s.cue; o.scratch = !!s.scratch; o.link = link; o.positionMs = s.lineMs; o.at = s.at; o.jumps = s.jumps
			o.pitch = s.pitch; o.master = s.master || d === lead; o.lead = s.master; o.bpm = s.bpm; o.currentBpm = s.currentBpm
			o.sync = s.sync; o.beat = g.beat.unnormalized || 0
			// The phase meter as this deck's header shows it: the peer's shadow header turns green with it (its copy is out of Sync).
			const pm = scPhaseMeterOf(d)
			o.phaseMeter = !!pm && !!pm.enabled; o.phaseActive = !!pm && !!pm.active; o.aligned = !!pm && !!pm.isAligned
			o.phase = o.aligned || !pm ? 0 : Math.round((Number(pm.phaseOffset) || 0) * 50) / 50
			o.active = d === scShadowActiveDeck // on this unit's active layer (#201)
			o.range = s.range; o.keylock = s.keylock // the peer's shadow deck shows the same range and key lock
			o.service = s.net && root.scOwnService ? root.scOwnService(d) : "" // #305: the peer's shadow header shows this track's service mark
			// What this deck's header and overview show beside the track; the peer's shadow deck shows them, its copy takes none.
			o.loop = !!g.loop.state; o.keyOffset = shift; o.stems = !!g.stemmed.state
			// The loop's ends (track ms): the peer's shadow deck turns where this one does (L4-2).
			const lsr = o.loop ? g.rate.value : 0
			o.loopIn = lsr > 0 ? Math.round(g.loopIn.value / lsr * 1e6) / 1e3 : 0
			o.loopOut = lsr > 0 ? Math.round(g.loopOut.value / lsr * 1e6) / 1e3 : 0
			o.slip = g.slip.state ? Math.max(1, g.slipPosition.unnormalized || 0) : 0 // slip active: its timeline, in samples
			o.shadowMaster = scShadowLead
			// Titles arrive after the load: re-read on a new track and every 2 s.
			if (fresh) {
				o.title = s.net ? g.title.string || g.trackName.string || "" : ""
				o.artist = s.net ? g.artist.string || "" : ""
				const last = now - cc.wasAt < 1000 && o.title === cc.was && o.artist === cc.wasBy
				if (last) o.title = o.artist = ""
				o.keyName = o.title ? g.currentKey.string || "-" : "" // with the title, as this deck's header writes it ("-": no key)
				const sr = g.rate.value, len = g.length.unnormalized
				o.durationMs = s.net && !last && sr > 0 && len > 0 ? Math.round(len / sr * 1000) : 0 // the peer tells its shadow deck's track by it
				scShadowTextAt[d] = !s.net || o.title ? now : 0 // Engine fills SongName after the load: retry until it does
			}
			o.dbg = ""
			// What the peer shows from this deck, as last sent in full.
			const sent = scShadowSent[n] || (scShadowSent[n] = {})
			// The peer carries the position on from the last full post at its pitch;
			// o.positionMs is the filtered line (scShadowTick), so a real slip only.
			let onLine = false
			if (sent.deck === d && sent.net === o.net && sent.playing === o.playing && !!sent.scratch === o.scratch && sent.pitch === o.pitch && sent.jumps === o.jumps) {
				if (o.scratch) {
					onLine = Math.abs(o.positionMs - sent.positionMs) <= 6
				} else {
					const expect = sent.positionMs + (o.playing ? (o.at - sent.at) * (1 + o.pitch / 100) : 0)
					onLine = Math.abs(o.positionMs - expect) <= (o.playing ? 15 : 0.5)
				}
			}
			if (!onLine || sent.cue !== o.cue || sent.master !== o.master || sent.masterPress !== o.masterPress || sent.lead !== o.lead || sent.sync !== o.sync || sent.cuePos !== o.cuePos ||
				sent.title !== o.title || sent.artist !== o.artist || sent.keyName !== o.keyName || sent.durationMs !== o.durationMs || sent.link !== o.link || sent.bpm !== o.bpm || sent.currentBpm !== o.currentBpm || sent.range !== o.range || sent.keylock !== o.keylock || sent.service !== o.service || sent.cuesRev !== cc.rev || sent.active !== o.active ||
				sent.loop !== o.loop || sent.loopIn !== o.loopIn || sent.loopOut !== o.loopOut || sent.keyOffset !== o.keyOffset || sent.stems !== o.stems || sent.slip !== o.slip ||
				sent.aligned !== o.aligned || sent.phaseActive !== o.phaseActive || sent.phaseMeter !== o.phaseMeter ||
				(sent.phase !== o.phase && now - scShadowPostAt >= 100)) edge = true // slip's timeline runs on: in full at every heartbeat while it is active
		}
		scShadowPostAt = now; scShadowPostPending = false
		// Nothing the peer shows changed: ping instead of serialising the decks again
		// (stream-sync keeps them live and extrapolated). Full post at least every 5 s.
		if (!edge && !scShadowPostFull && now - scShadowFullAt < 5000 && own.length === scShadowSent.length) {
			post.open("POST", "http://127.0.0.1:8080/v1/enginex/decks/alive")
			post.send()
			return
		}
		for (let n = 0; n < own.length; n++) {
			const o = own[n], sent = scShadowSent[n]
			sent.deck = o.deck; sent.net = o.net; sent.playing = o.playing; sent.cue = o.cue; sent.scratch = o.scratch; sent.jumps = o.jumps; sent.pitch = o.pitch
			sent.master = o.master; sent.masterPress = o.masterPress; sent.lead = o.lead; sent.sync = o.sync; sent.cuePos = o.cuePos; sent.title = o.title; sent.artist = o.artist; sent.keyName = o.keyName; sent.durationMs = o.durationMs
			sent.link = o.link; sent.bpm = o.bpm; sent.currentBpm = o.currentBpm; sent.range = o.range; sent.keylock = o.keylock; sent.service = o.service; sent.loop = o.loop; sent.loopIn = o.loopIn; sent.loopOut = o.loopOut; sent.keyOffset = o.keyOffset; sent.stems = o.stems; sent.slip = o.slip; sent.cuesRev = scShadowCueCache[o.deck].rev; sent.positionMs = o.positionMs; sent.at = o.at; sent.active = o.active
			sent.aligned = o.aligned; sent.phaseActive = o.phaseActive; sent.phaseMeter = o.phaseMeter; sent.phase = o.phase
		}
		scShadowSent.length = own.length
		scShadowFullAt = now; scShadowPostFull = false
		post.open("POST", "http://127.0.0.1:8080/v1/enginex/decks")
		post.send(JSON.stringify(own))
	}
	// One request at a time: Go holds it until the other player's state changes
	// (at most a second; 120 ms while CDJ positions refresh), so an edge arrives
	// here within a millisecond of its UDP.
	function scShadowPollIdle() {
		if (!scShadowIdle || scShadowDisplayOnly) return
		// A track can still be unloading locally after the peer is empty.
		const now = Date.now()
		for (let d = 1; d <= 4; d++) if (scFourDeckRole.indexOf(String(d)) < 0) root.scShadowEmpty(d, now)
	}
	function scShadowPoll() {
		let x = scShadowPollRequest
		if (!x) {
			x = new XMLHttpRequest()
			scShadowPollRequest = x
			x.onreadystatechange = function() {
				if (x.readyState !== 4) return
				let wait = 500
				try {
					if (x.status === 200) {
						const version = x.getResponseHeader("X-Shadow-State") || ""
						root.scShadowLive.seen = Date.now()
						if (root.scShadowDisplayOnly && version && version === root.scShadowResponseVersion && !root.scShadowEngineHeld()) {
							scShadowPollTimer.interval = 60; scShadowPollTimer.restart(); return
						}
						const unchanged = x.getResponseHeader("X-Shadow-Unchanged") === "1"
						const r = unchanged ? null : JSON.parse(x.responseText)
						if (unchanged || r.unchanged === true) {
							root.scShadowPollIdle()
							wait = 60
						} else {
							root.scShadowIdle = false
							root.scShadowResponseVersion = version
							root.scShadowDebug = !!r.debug
							root.scShadowApplyAll(r.decks || root.scShadowEmptyArray, r.displayOnly !== false)
							root.scShadowIdle = r.displayOnly === false && x.getResponseHeader("X-Shadow-Idle") === "1"
							const updated = r.ver !== undefined && r.ver !== root.scShadowVer
							const scratching = (r.decks || root.scShadowEmptyArray).some(d => !!d.scratch)
							wait = !r.role ? 500 : r.ver === undefined ? 120 : 60
							if (r.ver !== undefined && (updated || scratching)) wait = 1
							else if (r.ver === undefined && scratching) wait = 15
							if (r.ver !== undefined) root.scShadowVer = r.ver
						}
					}
				} catch (err) { console.warn("EngineX shadow decks: " + err) }
				scShadowPollTimer.interval = wait
				scShadowPollTimer.restart()
			}
		}
		if (x.readyState > 0 && x.readyState < 4) {
			if (Date.now() - scShadowPollAt < 3000) return
			x.abort()
		}
		++scShadowGen
		scShadowPollAt = Date.now()
		let scLines = null
		if (typeof root !== "undefined" && root && root.scTr) {
			for (let d = 1; d <= 4; d++) {
				try {
					const p = root.scTr(root.scShadowLinePaths[d - 1])
					if (p && p.state) (scLines || (scLines = [])).push(d)
				} catch (e) {}
			}
		}
		const scLineQuery = scLines ? "&line=" + scLines.join(",") : ""
		x.open("GET", "http://127.0.0.1:8080/v1/enginex/shadow?ver=" + scShadowVer + (scShadowIdle ? "&idle=1" : "") + scLineQuery)
		x.send()
	}
	// The Engine slots whose track is still on its way: stream-sync copies it, or
	// Engine loads it. Until Engine holds it (at.ready) the display renderer covers
	// the slot with the source's title, cover and the progress, as a stock deck
	// shows a track before its waveform; never "No Track Loaded" in between.
	function scShadowCovers(decks) {
		const out = []
		for (const e of decks) {
			const d = Number(e.deck), at = scShadowAt[d]
			if (e.displayOnly === true || e.lineIn || scFourDeckRole.indexOf(String(d)) >= 0 || !(e.path || e.loading)) continue
			if (e.path && at && at.ready && at.path === e.path) continue
			out.push({deck: d, key: e.key || "", title: e.title, artist: e.artist, bpm: e.bpm, pitch: e.pitch, durationMs: e.durationMs,
				loading: true, engine: true, copying: !e.path, progress: e.progress, error: e.error})
		}
		return out
	}
	// What a waveform lane says while it has nothing to draw: 0 nothing, 1 the copy
	// runs, 2 Engine loads the copy, 3 the source still computes the detail waveform,
	// 4-6 the copy failed (stream-sync tries again by itself): no file, no answer in time, other.
	function scShadowBusy(s, meta, detailed) {
		if (!s || s.stale || s.metadataOnly) return 0
		if (s.engine) return !s.copying ? 2 : s.error === "" ? 1 : s.error === "unavailable" ? 4 : s.error === "timeout" ? 5 : 6
		return s.loading || !meta || (meta.detailPending && !detailed) ? 3 : 0
	}
	// Engine mode: what the source deck's header shows and its copy here cannot know. The copy stays
	// out of Sync and the master selection (Engine Link carries both), and it is a bare file: Engine
	// here names it by its file name and analyses a key the source's library may not have. So the
	// stock header items (BpmInfo, JP07SyncIndicator, ArtistSong, KeyInfo) read the source's here. Display only.
	property var scShadowHead: ({})
	function scShadowHeadOf(d) { return scShadowHead[d] || scShadowEmptyObject }
	// A shadow slot holding a track Engine loaded for it (not one of this unit's own decks).
	function scShadowHeldBy(d) { return scFourDeckRole.indexOf(String(d)) < 0 && !!scShadowAt[d] && !!scShadowAt[d].path }
	function scShadowEngineHeld() { return scShadowHeldBy(1) || scShadowHeldBy(2) || scShadowHeldBy(3) || scShadowHeldBy(4) }
	function scShadowApplyAll(decks, displayOnly) {
		scShadowDisplayOnly = displayOnly !== false
		if (scPairedOn) scPairedFollow(decks) // a GUI layer, no deck: every path
		const head = {}
		if (!scShadowDisplayOnly) for (const d of [1, 2, 3, 4]) {
			if (scFourDeckRole.indexOf(String(d)) >= 0) continue
			const e = decks.find(x => x.deck === d)
			if (e && e.path) {
				const h = head[d] = {master: typeof e.lead === "boolean" ? e.lead : e.master, sync: !!e.sync, title: e.title || "", artist: e.artist || "", keyName: e.keyName || "",
					loop: !!e.loop, keyOffset: e.keyOffset || 0, stems: !!e.stems, slip: e.slip || 0, service: e.service || ""}
				// The source's phase meter; a CDJ or an older sender sends none and the copy's own stays.
				if (typeof e.aligned === "boolean") { h.aligned = e.aligned; h.phaseActive = !!e.phaseActive; h.phaseMeter = !!e.phaseMeter; h.phase = Number(e.phase) || 0 }
			}
			// The last track is still on the deck (the next one's copy on its way, the peer gone): its
			// header stays until it is unloaded. Without it the header read the copy's file name and key.
			else if (scShadowHead[d] && (scShadowAt[d] || {}).path) head[d] = scShadowHead[d]
		}
		if (JSON.stringify(head) !== JSON.stringify(scShadowHead)) scShadowHead = head
		let peerLead = 0, peerPlaying = false
		for (const e of decks) { if (e.shadowMaster && !e.stale) peerLead = e.shadowMaster; if (e.playing && !e.cue && !e.stale) peerPlaying = true }
		scShadowPeerLead = peerLead; scShadowPeerPlaying = peerPlaying
		if (scShadowDisplayOnly) {
			// No Planck reads/writes or legacy helpers here, even when path is empty. The one
			// exception: Shadow Deck Mode switched live to All CDJ Mode while Engine still holds a
			// shadow track it loaded: that track goes, as when its source turns into a CDJ.
			// The poll keeps applying unchanged replies until it is gone (scShadowEngineHeld).
			const now = Date.now()
			for (const d of [1, 2, 3, 4]) if (scShadowHeldBy(d)) root.scShadowEmpty(d, now)
			scShadowCdjMaster = false // display flags must never suppress the real network master
			scShadowLineMask = 0
			scShadowEngineMask = 0
			scShadowApplyDisplay(decks)
			return
		}
		// Per slot: a deck with displayOnly (a CDJ whose file Engine cannot have, or on
		// a Line In channel) goes to the display renderer, the others (EngineX peers,
		// CDJs playing from a stick) through Engine. Both work side by side.
		let mask = 30, lineMask = 0, master = false
		for (const e of decks) {
			if (e.displayOnly === true) mask &= ~(1 << e.deck)
			else {
				if (e.lineIn) lineMask |= 1 << e.deck
				if (e.master) master = true // display flags must never suppress the real network master
			}
		}
		scShadowEngineMask = mask
		scShadowLineMask = lineMask
		root.scShadowCdjMaster = master
		for (const e of decks) if (e.displayOnly !== true) root.scShadowApply(e)
		scShadowApplyDisplay(decks.filter(e => e.displayOnly === true).concat(scShadowCovers(decks))) // the slots Engine holds are cleared there
		const now = Date.now()
		for (const d of [1, 2, 3, 4]) {
			if (scFourDeckRole.indexOf(String(d)) >= 0) continue
			const e = decks.find(x => x.deck === d)
			const at = scShadowAt[d]
			// A slot whose source became a CDJ falls through: scShadowEmpty unloads what Engine still holds.
			// loading: Go is still copying the track, wait for it. Not with the source's
			// previous track on the deck: that one goes now, as when the source ejects.
			if (e && e.displayOnly !== true && (e.path || e.loading) && !(!e.path && e.id && at && at.path && at.id !== e.id)) {
				if (at) at.emptyAt = 0
				continue
			}
			root.scShadowEmpty(d, now)
		}
	}
	// The other player went away (off, rebooting) or ejected its track: stop this
	// shadow deck and, after 350 ms (one dropped update must not eject), unload it
	// so no stale track or waveform stays, handing master back to our own deck.
	function scShadowEmpty(d, now) {
		// A display slot is Engine's business only while our own load is still on it.
		if ((scShadowDisplayOnly || ((scShadowEngineMask >> d) & 1) === 0) && !(scShadowAt[d] && scShadowAt[d].path)) return
		const at = scShadowAt[d] || (scShadowAt[d] = {path: ""})
		at.landing = undefined
		scShadowScratchRelease(d, at)
		scShadowNudgeDrop(at, now)
		root.scShadowFeed(d, null, null, 0)
		// On an all-in-one console (#160), leave Decks 3/4 alone unless a shadow peer loaded them.
		if (!root.scPlayer && !at.path) return
		const pPlay = root.scTr("/Engine/Deck" + d + "/Play")
		if (pPlay && pPlay.state) pPlay.state = false
		if (!at.emptyAt) at.emptyAt = now
		if (now - at.emptyAt < 350 || !(at.path || (root.scTr("/Engine/Deck" + d + "/Track/SongLoaded") || {}).state)) return
		// Standalone players share Sync/master through Engine Link; consoles (#160) need presses.
		if ((!at.link || !root.scPlayer || at.nativeSync) && (root.scTr("/Engine/Deck" + d + "/SyncMode") || {}).string !== "Off") scPress("/Engine/Deck" + d + "/UnSync", true)
		if ((!at.link || !root.scPlayer) && (root.scTr("/Engine/Deck" + d + "/DeckIsMaster") || {}).state) {
			const m0 = scFourDeckRole.split("")[0]
			if (m0) scPress("/Engine/Deck" + m0 + "/RequestMaster")
		}
		const u1 = root.scTr("/Engine/Deck" + d + "/Unload")
		if (u1) u1.state = true
		const u2 = root.scTr("/Engine/Deck" + d + "/Track/Unload")
		if (u2) u2.state = true
		scShadowMirrorOff(d, at.mirror)
		delete scShadowAt[d]
		if (scShadowHead[d]) { const head = Object.assign({}, scShadowHead); delete head[d]; scShadowHead = head }
	}
	function scShadowApply(e) {
		const d = e.deck
		if (((scShadowEngineMask >> d) & 1) === 0) return
		if (scFourDeckRole.indexOf(String(d)) >= 0 || !e.path) return
		const g = p => root.scTr("/Engine/Deck" + d + p)
		const now = Date.now()
		let at = scShadowAt[d] || {path: ""}
		// The source's key (e.id) says which track this is, not the path alone: the
		// same path can be another file, and a track loaded again is a new load.
		const id = e.id || e.path
		if (at.path !== e.path || at.id !== id) {
			scShadowScratchRelease(d, at)
			scShadowNudgeDrop(at, now)
			at = scShadowAt[d] = {path: e.path, id: id, pendingLoad: true, tries: 0, seekAt: 0, seeks: 0, loads: at.loads || 0, jumps: e.jumps, nativeSync: !!at.nativeSync, mirror: at.mirror}
		}
		if (at.pendingLoad) {
			root.scShadowFeed(d, e, null, 0) // the line is the new copy's own until it is loaded
			root.scShadowLoad(d, at, e, now)
			return
		}
		const wasScratch = !!at.scratch
		if (!e.scratch || e.stale) scShadowScratchRelease(d, at)
		if (!root.scShadowHolds(d, at, e, now)) return
		at.ready = true
		if (root.scShadowEnd(d, at, e, now)) return
		at.link = e.link || ""
		at.rate = scShadowRate(e)
		scShadowMirror(d, at, now)
		const nudgePath = at.link ? "/Engine/BeatInfoSenderControl/" + at.link + "/PositionInSamples" + (e.src >= 1 && e.src <= 4 ? e.src : d) : ""
		if (at.nudgePath !== nudgePath) { at.nudgePath = nudgePath; at.nudgeMirror = nudgePath ? root.scTr(nudgePath) : null }
		if (!root.scPausedShadowFollow && at.nudgeMirror && e.playing && !e.scratch && !e.sync && !scShadowNudgeTimer.running) scShadowNudgeTimer.start()
		at.loop = e.loop && e.loopOut > e.loopIn && e.loopIn >= 0 ? {in: e.loopIn, out: e.loopOut, pos: e.positionMs, at: e.at || now} : null
		if (!root.scPausedShadowFollow && at.loop && e.playing && !scShadowLoopTimer.running) scShadowLoopTimer.start()
		// In the source's loop its line runs on past the loop out: it is back at the loop in.
		const loopWrap = ms => at.loop && ms > at.loop.out ? at.loop.in + (ms - at.loop.in) % (at.loop.out - at.loop.in) : ms
		scShadowCues(d, at, e, now)
		// Updates sent before an Engine Link edge arrive after it: skip them, or
		// they would undo the edge for a moment.
		if (now - (at.linkAt || 0) < 300 && (e.playing && !e.cue) !== at.linkPS) return
		if (e.cue && at.linkCueOff && now - at.linkCueOff < 300) return
		const local = !!g("/PlayState").state
		// Heartbeats can keep the same sequence. The landing observer still
		// needs their liveness and carried source line on every delivery.
		at.sourceTarget = loopWrap(e.positionMs + (e.playing && !e.scratch && e.at ? Math.max(0, now - e.at) * at.rate : 0))
		at.sourceAt = now; at.sourcePlaying = !!e.playing && !e.stale
		at.feedMs = loopWrap(e.positionMs); at.feedAt = e.at || 0
		const feedRate = e.playing && !e.scratch && !e.stale ? at.rate : 0
		if (!at.sourcePlaying || !e.sync || !e.link || !root.scPlayer || at.nativeSync || (e.sync && e.pitch > 100)) at.landing = undefined
		if (e.seq && e.seq === at.lastSeq && e.playing === local && !at.wantMaster && !at.check && !at.nativeSync && !e.scratch && !wasScratch) {
			if (!at.scratch) root.scShadowFeed(d, e, at, feedRate)
			return
		}
		at.lastSeq = e.seq
		const wasPreview = at.preview
		at.preview = !!e.cue
		if (!e.playing) at.pausedAt = e.positionMs
		// The CDJ took master: so does its shadow deck, and Engine drops it on ours
		// (one master). Only after the change (for 5 s), so pressing MASTER here
		// afterwards wins it back.
		// Standalone players share master through Engine Link; consoles (#160) need the shadow master.
		if ((!e.link || !root.scPlayer) && e.master && !at.master) at.wantMaster = now + 5000
		if (!e.master || (e.link && root.scPlayer)) at.wantMaster = 0
		at.master = !!e.master
		const sr = at.sampleRate || (at.sampleRate = g("/Track/SampleRate").value), len = g("/Track/TrackLength").unnormalized
		if (!(sr > 0 && len > 0)) return
		const syncEdge = !!e.sync && at.sourceSync === false
		const tempoStep = at.sourceRate !== undefined && Math.abs(at.rate - at.sourceRate) > 2e-4
		at.sourceSync = !!e.sync
		at.sourceRate = at.rate
		const seek = ms => root.scShadowSeek(d, at, ms)
		// e.at is when Go extrapolated e.positionMs; this runs later on a busy GUI
		// thread, so carry the target to now before comparing.
		const target = loopWrap(e.positionMs + (e.playing && !e.scratch && e.at ? Math.max(0, now - e.at) * scShadowRate(e) : 0))
		if (!at.scratch) root.scShadowFeed(d, e, at, feedRate)
		const posMs = g("/Track/TrackPosition").unnormalized / sr * 1000
		const drift = target - posMs // > 0: behind
		const meanReady = at.env !== undefined && now - at.envT0 >= 300
		const ownLine = meanReady ? at.env + at.envRate * (now - at.envT0 + 18) : posMs
		const phaseDrift = target - ownLine
		at.drift = drift
		const pSync = g("/SyncMode")
		const synced = !!pSync && pSync.string !== "" && pSync.string !== "Off"
		// CDJs and consoles (#160) need Engine Sync here. A standalone peer's synced deck
		// sends its exact rate (CurrentBPM), which the fader and the loop below follow.
		// The fader's native input is bounded to 0..1 (at most +100%).
		// Native Sync has its own rate modifier: use it for a linked source past
		// that stop. Keep ownership until its Sync is released, including a new
		// track. UnSync retains the native rate until the source moves its fader.
		if (e.link && root.scPlayer && e.sync && e.pitch > 100) at.nativeSync = true
		const wantSync = !!e.sync && (!e.link || !root.scPlayer || at.nativeSync)
		const phaseFollower = !!e.link && root.scPlayer && !at.nativeSync && !!e.sync
		if (at.nativeSync && !e.sync && !synced && e.pitch <= 100) at.nativeSync = false
		const dbg = act => { if (root.scShadowDebug) root.scShadowDbg({deck: d, act: act, posMs: Math.round(posMs), target: Math.round(target), drift: Math.round(drift), sd: Math.round(at.sd || 0), pitch: e.pitch, pll: at.pll || 0, range: g("/SpeedRange").string, sync: !!e.sync, synced: synced, bpm: e.bpm, currentBpm: e.currentBpm, beat: e.beat, jumps: e.jumps, seeks: at.seeks || 0, master: !!g("/DeckIsMaster").state, link: !!e.link}) }
		if (!e.playing) at.pll = 0
		// e.pitch is rounded to 0.01 %: at 138 BPM that alone slipped 4 ms a minute.
		// The fader goes to the source's tempo ratio, so the BPM shown is the source's.
		const exact = e.bpm > 0 && e.currentBpm > 0 ? (e.currentBpm / e.bpm - 1) * 100 : NaN
		// Native Sync can pull the source's phase in after its tempo changed.
		// Watch its posted line through a bounded transition, without confusing our own raw
		// decoder position with another source change. Heartbeats stay on line.
		const sourceDelta = target - at.phaseLine - (now - at.phaseAt) * at.phaseRate
		const phaseStep = now < (at.phaseUntil || 0) && Math.abs(sourceDelta) > 20 * at.rate
		// A separate large cue/jump remains an immediate transport command,
		// including after this transition spent its compensation budget.
		const newJump = e.jumps !== at.jumps && Math.abs(sourceDelta) > 180 * Math.max(1, at.rate)
		if (syncEdge || tempoStep || phaseStep) {
			if (syncEdge || tempoStep) {
				if (phaseFollower && (syncEdge || now >= (at.phaseHardUntil || 0))) {
					at.phaseHardUntil = now + 4000; at.transitionSeeks = 0
				}
				at.phaseUntil = phaseFollower ? Math.min(at.phaseHardUntil, now + 1000) : now + 1000
				if (at.landing && Math.abs(at.landing.rate - at.rate) > 2e-4) at.landing = undefined
			} else if (phaseFollower) at.phaseUntil = Math.min(at.phaseHardUntil, Math.max(at.phaseUntil, now + 500))
			at.phaseStableAt = now
			at.phaseLine = target; at.phaseAt = now; at.phaseRate = at.rate
			if (scShadowBent && scShadowBent.at === at) scShadowBendEnd()
			at.fine = undefined
		}
		if (newJump) {
			// Cues and loop wraps keep their original one-seek transport path.
			// They do not replenish or inherit Sync's compensation budget.
			at.landing = undefined; at.phaseHardUntil = 0; at.phaseUntil = 0; at.transitionSeeks = 0
			at.phaseLine = target; at.phaseAt = now; at.phaseRate = at.rate
		}
		// Paused follow too: the copy's fader is what its header shows (BPM, pitch %), and a paused deck does not move with it.
		if (!(wantSync && synced) && !(at.nativeSync && e.pitch > 100)) scShadowSpeed(d, Math.abs(exact - e.pitch) < 0.02 ? exact : e.pitch, e.range)
		const pKey = g("/Track/KeyLock")
		if (root.scPausedShadowFollow) {
			// The copy is display-only audio. Keep its transport paused, while the
			// native render hook follows the source feed. The stock overview/time
			// properties get a low-rate seek and jump edges get one immediately.
			if (pKey && pKey.state) pKey.state = false
			const jump = e.jumps !== at.pausedFollowJumps
			if (local) g("/Play").state = false
			if (jump || now - (at.pausedFollowSeekAt || 0) >= 1000) {
				seek(at.sourceTarget)
				at.pausedFollowSeekAt = now
			}
			at.pausedFollowJumps = e.jumps
			at.cmd = false
			if (e.scratch && !e.stale) {
				// The source's hand: its line (scShadowScratchTimer) goes into the feed with its
				// speed, backwards too. Nothing is written to this deck's scratch wheel.
				if (!at.scratch) {
					at.scratchMove = true; at.scratchPosition = g("/Track/TrackPosition")
					at.scratchMirror = at.link ? root.scTr("/Engine/BeatInfoSenderControl/" + at.link + "/PositionInSamples" + (e.src >= 1 && e.src <= 4 ? e.src : d)) : null
					at.scratchOwn = null; at.scratchPush = undefined
				}
				at.scratch = true
				if (e.positionMs !== at.scratchPush) { at.scratchPush = e.positionMs; at.scratchPushAt = e.at || now }
				scShadowScratchTimer.start()
			}
			return dbg("paused-follow")
		}
		if (typeof e.keylock === "boolean" && pKey && !!pKey.state !== e.keylock) pKey.state = e.keylock
		// Play, CUE held, pause, CUE released: on the first update that shows it.
		// at.cmd only stops rewriting the same state while Engine follows (a frame
		// or two); a change of the source's state always goes through.
		if (e.playing !== local) {
			at.landing = undefined
			if (scShadowBent && scShadowBent.at === at) scShadowBendEnd()
			if (at.cmd !== e.playing || now >= at.cmdUntil) {
				if (e.playing) {
					if (Math.abs(drift) > 25) seek(target)
					g("/Play").state = true
				} else {
					g("/Play").state = false
					// CUE released: back on the cue point. After a preview the sender's
					// TrackPosition may not have jumped back yet; the preview started there.
					const back = wasPreview && at.pausedAt !== undefined ? at.pausedAt : e.positionMs
					seek(back)
					at.target = back
					at.check = now + 60 // and where it landed once Engine stopped
				}
				at.cmd = e.playing
				at.cmdUntil = now + 250
				at.jumps = e.jumps
				at.sd = undefined
				dbg(e.playing ? "play" : "pause")
			}
			return
		}
		at.cmd = undefined
		// Engine ignores RequestMaster on a stopped deck: press it once this one
		// plays, again until it is master.
		if (at.wantMaster && now < at.wantMaster && !g("/DeckIsMaster").state && local && now >= (at.pressed || 0)) {
			scPress("/Engine/Deck" + d + "/RequestMaster")
			at.pressed = now + 800
		}
		if (g("/DeckIsMaster").state) at.wantMaster = 0
		// The CDJ's BEAT SYNC is Engine's own Sync on the shadow deck: Engine then
		// holds its tempo and phase to the master, so no fader and few seeks here.
		// Standalone players with an EngineX peer (e.link) share Engine Link sync natively,
		// and pressing Sync/UnSync on a shadow deck fought the stock SYNC and MASTER buttons.
		if ((!e.link || !root.scPlayer || at.nativeSync) && wantSync !== synced && now >= (at.syncAt || 0)) {
			scPress("/Engine/Deck" + d + (wantSync ? "/Sync" : "/UnSync"))
			at.syncAt = now + 800
		}
		if (e.scratch && !e.stale) {
			at.landing = undefined; at.phaseUntil = 0; at.env = undefined; at.fine = undefined; at.over = 0; at.wide = false
			if (scShadowBent && scShadowBent.at === at) scShadowBendEnd()
			const en = g("/ExternalScratchWheelScratchEnable"), tc = g("/ExternalScratchWheelTouch"), mv = g("/ExternalScratchWheelMove")
			if (!at.scratch) {
				at.scratchEnable = en ? !!en.state : undefined
				at.scratchTouch = tc ? !!tc.state : undefined
				at.scratchPosition = g("/Track/TrackPosition"); at.scratchMove = mv
				at.scratchMirror = at.link ? root.scTr("/Engine/BeatInfoSenderControl/" + at.link + "/PositionInSamples" + (e.src >= 1 && e.src <= 4 ? e.src : d)) : null
				at.scratchOwn = null; at.scratchPush = undefined
			}
			if (en && !en.state) en.state = true
			if (tc && !tc.state) tc.state = true
			at.scratch = true
			if (e.positionMs !== at.scratchPush) { at.scratchPush = e.positionMs; at.scratchPushAt = e.at || now }
			scShadowScratchTimer.start()
			at.jumps = e.jumps
			return dbg("scratch")
		}
		if (wasScratch) {
			// Let go while it plays, the deck plays on the frames' one sample behind (25-45 ms, measured).
			// Jog ticks sent with the release do nothing, and a pitch bend by the last samples' speed went
			// the wrong way when the source had just turned (both measured): one seek, as before.
			if (Math.abs(drift) > 35 && now - at.seekAt >= 80) {
				seek(target); at.jumps = e.jumps
				return dbg("scratch-end")
			}
			at.target = undefined // paused, it stopped that sample short: where the source rests is a new position, though it be the old one
		}
		if (!e.playing) {
			at.landing = undefined; at.phaseUntil = 0
			// Paused: seek once per source position (the cue point moved, jog
			// search) and check the landing once. It is off by a decoder frame, or
			// a beat with Quantize, and seeking again every tick replayed it.
			at.jumps = e.jumps
			const fresh = at.target === undefined || at.target === null || Math.abs(e.positionMs - at.target) > 5
			const check = at.check && now >= at.check
			at.sd = undefined
			if ((fresh || check) && Math.abs(drift) > 10 && now - at.seekAt >= 40) {
				seek(e.positionMs)
				at.target = e.positionMs
				at.check = fresh ? now + 60 : 0
				dbg("seek")
			} else if (check) at.check = 0
			scShadowBeat(d, at, e, drift, now)
			return
		}
		at.target = null
		// Playing: a seek flushes Engine's decoder and waveform (the visible snap), so
		// it is for source discontinuities, or a persistent gap past lim.
		// at.wide: two such seeks within 10 s did not land (Quantize snaps to a
		// beat). Steady drift below that is closed by the fader instead (at.pll).
		// A linked copy still follows the source's song position: native beat Sync
		// can choose another beat. Seeking drops it to native tempo Sync.
		const lim = wantSync && synced && !at.nativeSync ? 2000 : at.wide ? 800 : 300
		const jumpMs = e.link && root.scPlayer && e.sync ? 20 * Math.max(1, at.rate) : 60
		const jump = e.jumps !== at.jumps && Math.abs(drift) > jumpMs
		// A Sync edge or tempo step is a new phase/rate, not clock drift. Apply
		// it on this update, with the speed already set above. Keep small audio
		// block noise on the existing bend path and never snap on a heartbeat.
		const snap = (!wantSync || at.nativeSync) && (syncEdge || tempoStep || phaseStep) &&
			Math.abs(phaseFollower && meanReady ? phaseDrift : drift) > (phaseFollower && meanReady ? 35 : 20) * at.rate
		if (!jump) at.jumps = e.jumps
		at.over = Math.abs(drift) > lim ? (at.over || 0) + 1 : 0
		if (snap || (jump && now - at.seekAt >= 80) || (at.over >= 3 && now - at.seekAt >= 1000)) {
			// Coalesce new source positions while a native seek is outstanding.
			// A seek freezes the playing transport before it resumes; another
			// request would repeat that loss, not correct its landing.
			const observe = phaseFollower && !!at.line && now < (at.phaseHardUntil || 0)
			if (observe && (at.landing || (at.transitionSeeks || 0) >= 2)) {
				at.jumps = e.jumps; at.over = 0
				return dbg(at.landing ? "landing" : "transition")
			}
			if (!jump && !snap) {
				at.wide = at.wide || now - (at.lastSteady || 0) < 10000
				at.lastSteady = now
			}
			if (scShadowBent && scShadowBent.at === at) scShadowBendEnd()
			if (observe && (snap || jump)) root.scShadowLandingSeek(d, at, target, ownLine, now, 0, meanReady)
			else seek(target)
			at.jumps = e.jumps
			at.over = 0
			at.seeks = (at.seeks || 0) + 1
			at.pll = 0
			at.sd = undefined
			dbg(snap ? "snap" : jump ? "jump" : "seek")
			return
		}
		// Never steer /Engine/DeckN/Speed with a synthetic PLL: changing Speed alters
		// the displayed CurrentBPM on screen ("BPM moving back and forth") and forces
		// Engine's Elastique time-stretcher to re-tune every few seconds (3-5 s stutter).
		// Both SC5000 decks run on 20 ppm crystals at the exact unrounded tempo ratio.
		// What is left (a seek lands tens of ms off, the source was nudged or pulled
		// in by its Sync, the two clocks) was never closed below lim: 105 ms ahead on
		// one player, 38 ms behind on the other, under a green phase meter. It is
		// closed the way a DJ does, with Engine's PITCH BEND (scShadowBend), measured
		// against the deck's own line (scShadowLine). The source posts its newest
		// audio block, 18 ms of wall time ahead of the mean of its raw positions
		// (measured), and that line still moves +-6 ms: the gap is averaged over
		// 8 s (a step past 15 ms at once) and, while that average is under 10 s old,
		// only bent past 12 ms. At 6 ms on a 2 s old line the deck was bent 55 times
		// in six minutes, to and fro.
		if (wantSync && synced && !at.nativeSync) return dbg("sync")
		if (at.landing) return dbg("landing")
		if (now - at.seekAt < 300) return dbg("settle")
		// A nudge the mirror has shown (scShadowNudgeTick) reaches this line seconds later.
		if (now < (at.nudgeUntil || 0)) return dbg("nudge")
		at.sd = at.sd === undefined ? drift : at.sd * 0.85 + drift * 0.15
		at.pll = 0
		if (scShadowBent && scShadowBent.at === at) return dbg("bending")
		const age = at.env !== undefined ? now - at.envT0 : 0
		// A gap past 40 ms (a play start: the source's first line is 80-120 ms off the
		// one it settles on) is no noise: bent after 1 s, not left for 2 s more.
		const gap = age >= 1000 ? target - at.env - at.envRate * (now - at.envT0 + 18) : 0
		if (age >= 2000 || Math.abs(gap) > 40) {
			at.fine = at.fine === undefined || Math.abs(gap - at.fine) > 15 ? gap : at.fine + (gap - at.fine) * Math.min(1, (now - at.fineAt) / 8000)
			at.fineAt = now
			// 12 and 6 ms on screen and in the air: of the deck's own time at its rate
			// (at -50 % the copy stood 13, then 23 ms off the grid for 10 s, rec14-a).
			if (Math.abs(at.fine) > (age < 10000 ? 12 : 6) * at.rate && Math.abs(at.fine) <= lim) {
				scShadowBend(d, at, at.fine)
				return dbg("bend")
			}
		}
		dbg("steady")
	}
	// Seek loss is measured against the issued command, never against a source
	// that may still be pulling phase. Only one compensated correction is allowed.
	function scShadowLandingSeek(d, at, target, oldLine, now, loss, oldWarm) {
		const requested = target + loss
		const issued = root.scShadowSeek(d, at, requested)
		if (!isFinite(issued)) return
		at.transitionSeeks = (at.transitionSeeks || 0) + 1
		at.landing = {at: at.seekAt, target: issued, rate: at.rate, old: oldLine, uncertain: !oldWarm,
			lastAt: now, lastPos: oldLine, first: 0, values: [], learned: false}
	}
	function scShadowLandingTick(now) {
		for (const d in scShadowAt) {
			const at = scShadowAt[d], b = at.landing, l = at.line
			if (!b || !l) continue
			if (scShadowDisplayOnly || !root.scPlayer || !at.sourcePlaying || !at.link || at.nativeSync ||
				!l.play.state || (l.loaded && !l.loaded.state) || !(b.rate > 0) || !(l.sr.value > 0) ||
				((scShadowEngineMask >> d) & 1) === 0 || scFourDeckRole.indexOf(String(d)) >= 0 ||
				now - at.sourceAt > 1500 || (!b.learned && now - b.at > 1500) || now >= at.phaseHardUntil ||
				Math.abs(at.rate - b.rate) > 2e-4 || (scShadowBent && scShadowBent.at === at)) {
				at.landing = undefined; continue
			}
			const pos = l.pos.unnormalized / l.sr.value * 1000, dt = now - b.lastAt
			const progress = pos - b.lastPos
			b.lastAt = now; b.lastPos = pos
			if (now - b.at < 60 || dt <= 0 || progress <= dt * b.rate * 0.25 || Math.abs(pos - b.target) < 3 * b.rate) continue
			const sample = pos - (now - b.at) * b.rate
			// An old advancing line is not proof of landing. Reject its whole
			// audio-block uncertainty band, including the occasional high read.
			if (sample >= b.old - (b.uncertain ? 50 : 40) * b.rate && sample <= b.old + (b.uncertain ? 50 : 20) * b.rate) continue
			if (!b.first) b.first = now
			b.values.push(sample); if (b.values.length > 4) b.values.shift()
			if (b.values.length < 3 || now - b.first < 80) continue
			const sorted = b.values.slice().sort((a, c) => a - c)
			// Several samples must describe one new playback line; a seek's
			// discontinuity or a still-frozen decoder is not a loss estimate.
			if (sorted[sorted.length - 1] - sorted[0] > 40 * b.rate) continue
			// Use the follower's mean-line convention (+18 ms of audio-block
			// lag), rather than learning ordinary raw-read lag as seek loss.
			// The middle pair rejects one stale low or ahead-of-line sample.
			const mid = Math.floor(sorted.length / 2)
			const line = (sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2) + 18 * b.rate
			const loss = b.target - line
			if (!(loss >= 0 && loss <= 500 * b.rate)) { at.landing = undefined; continue }
			if (!b.learned) {
				b.learned = true; at.env = undefined; at.fine = undefined
				at.seekLoss = loss; at.seekLossAt = now
				if (root.scShadowDebug) root.scShadowDbg({deck: Number(d), act: "landed", lossMs: loss / b.rate, samples: b.values.length})
			}
			if (now - at.phaseStableAt < 350) continue
			const source = at.sourceTarget + (now - at.sourceAt) * at.rate
			const observed = line + (now - b.at) * b.rate
			if (at.transitionSeeks >= 2) {
				at.landing = undefined; continue
			}
			// A first landing can temporarily coincide with the moving source.
			// Keep observing through this transition: a later phase update uses
			// the same correction budget and cannot become a second bare seek.
			if (Math.abs(source - observed) <= 20 * at.rate) continue
			root.scShadowLandingSeek(Number(d), at, source, observed, now, loss, true)
			at.seeks = (at.seeks || 0) + 1
			if (root.scShadowDebug) root.scShadowDbg({deck: Number(d), act: "trim", lossMs: loss / at.rate, target: source + loss})
		}
	}
	// The shadow deck's own line: the mean of position - rate * time over 5 s, in
	// at.env at the rate frozen in at.envRate since at.envT0. Not the upper envelope
	// the sender posts: that rides on the one raw position in sixty that reads
	// 13 ms ahead, so for seconds after every new line (a bend, a seek) it read
	// 4-10 ms low and the deck was bent forward, then back when the next one came.
	function scShadowLine(now) {
		if (scShadowDisplayOnly) return
		for (const d in scShadowAt) {
			const at = scShadowAt[d]
			if (!at.ready) continue
			const l = at.line || (at.line = {pos: root.scTr("/Engine/Deck" + d + "/Track/TrackPosition"), play: root.scTr("/Engine/Deck" + d + "/PlayState"), sr: root.scTr("/Engine/Deck" + d + "/Track/SampleRate"), loaded: root.scTr("/Engine/Deck" + d + "/Track/SongLoaded")})
			if (!l.play.state || !(at.rate > 0) || !(l.sr.value > 0)) { at.env = undefined; continue }
			// 60 ms off the line is no block of audio (22 ms at most) but a seek that
			// landed after the line began: averaged in, a start at 41 s read 800 ms.
			const pos = l.pos.unnormalized / l.sr.value * 1000
			const fresh = at.env === undefined || Math.abs(at.rate - at.envRate) > 2e-4 || Math.abs(pos - at.envRate * (now - at.envT0) - at.env) > 60
			if (fresh) { at.envT0 = now; at.envRate = at.rate; at.envN = 1; at.fine = undefined }
			const raw = pos - at.envRate * (now - at.envT0)
			at.env = fresh ? raw : at.env + (raw - at.env) * Math.max(1 / ++at.envN, (now - at.envAt) / 5000)
			at.envAt = now
		}
	}
	// Engine's pitch bend (the PITCH BEND buttons) runs a deck 7 % fast or slow
	// while held (measured on a JP07: 27 ms in 400 ms; 7 % of its own speed: at
	// -50 % a 1.36 s bend moved it 51 ms, not 95). No seek, which flushes the
	// decoder and snaps the waveform, and no Speed change: the BPM shown stays the
	// source's. One deck at a time, 80 % of the gap, 1.5 s at most; the line is
	// measured anew after it.
	property var scShadowBent: null
	Timer { id: scShadowBendTimer; onTriggered: root.scShadowBendEnd() }
	function scShadowBend(d, at, ms) {
		if (scShadowBent) return
		const p = root.scTr("/Engine/Deck" + d + "/Track/Nudge" + (ms > 0 ? "Forward" : "Backward"))
		if (!p) return
		p.state = true
		scShadowBent = {p: p, at: at}
		scShadowBendTimer.interval = Math.min(1500, Math.abs(ms) * 0.8 / (0.07 * (at.rate > 0 ? at.rate : 1)))
		scShadowBendTimer.restart()
	}
	function scShadowBendEnd() {
		const b = scShadowBent
		if (!b) return
		scShadowBent = null
		scShadowBendTimer.stop()
		b.p.state = false
		b.at.env = undefined
	}
	// A jog nudge on the source (its platter's edge turned while it plays) took seconds to show:
	// the sender posts it past 15 ms, Go wakes the peer past 12 ms (1 s poll), and the line above
	// is a 5 s mean bent past an 8 s average. Stock's mirror (scShadowMirror) has the source's
	// exact position every period. Read every frame, each period is seen with its own travel;
	// what the source travels past its fader line is bent into the shadow deck at once with
	// the PITCH BEND of scShadowBend (7 %) until it has gone as far, and the line holds off 2 s.
	// Travel more than a quarter off its periods' (a jump, a loop, a scratch, a stall) starts it anew.
	Timer { id: scShadowNudgeTimer; interval: 16; repeat: true; onTriggered: root.scShadowNudgeTick(Date.now()) }
	function scShadowNudgeTick(now) {
		let live = false
		for (const d in scShadowAt) {
			const at = scShadowAt[d], m = at.nudgeMirror, l = at.line
			let n = at.nudge
			let raw = -1
			if (m && at.ready && at.sourcePlaying && !at.sourceSync && !at.scratch && !at.landing && !scShadowDisplayOnly &&
				at.rate > 0 && at.sampleRate > 0 && l && l.play.state && now - at.seekAt >= 300) {
				live = true
				try { raw = m.value } catch (err) {}
			}
			// A lost mirror (-1, NaN, a throw) can no longer tell when a bend has gone far enough.
			if (!(typeof raw === "number" && isFinite(raw) && raw >= 0)) { scShadowNudgeDrop(at, now); continue }
			const pos = raw / at.sampleRate * 1000
			if (!n || n.rate !== at.rate) {
				if (n && n.dir) scShadowNudgeEnd(at, n, now)
				at.nudge = {raw: pos, seen: now, rate: at.rate, period: 0, step: 0, extra: 0, done: 0, dir: 0, prop: null, at: now, quiet: now, run: 0, active: false}
				continue
			}
			if (n.dir) n.done += n.dir * 0.07 * at.rate * (now - n.at)
			n.at = now
			if (pos !== n.raw) {
				// Engine counts the source's position in audio blocks: each change is a whole number of
				// periods, told by the travel and checked against the time (34.8 ms a period on a JP07).
				const gap = now - n.seen, travel = pos - n.raw
				const k = n.step ? Math.max(1, Math.round(travel / n.step)) : 1
				const r = n.step ? travel / k / n.step : 0
				n.raw = pos; n.seen = now
				if (!n.step || travel < n.step * 0.75 || Math.abs(r - 1) > 0.25 || (n.period && Math.abs(k - gap / n.period) > Math.max(1, k * 0.5))) {
					if (n.dir) scShadowNudgeEnd(at, n, now)
					n.step = travel > 0 && gap < 200 ? travel : 0; n.period = 0; n.extra = n.done = 0; n.run = 0; n.active = false
					continue
				}
				n.period = n.period ? n.period + (gap / k - n.period) * 0.1 : gap / k
				// A JP07 sends every third audio block: steady periods travel alike to a sample. A
				// stream that does not (the sandbox's null audio clock) is never taken for a nudge:
				// one counts only after 8 alike periods, and lasts until they are alike again.
				if (Math.abs(r - 1) < 0.005) {
					if (++n.run === 8 && root.scShadowDebug) root.scShadowDbg({deck: Number(d), act: "nudge-ready", step: n.step, period: n.period})
					if (!n.dir && Math.abs(n.extra - n.done) < 1) n.step += (travel / k - n.step) * 0.05
				} else if (n.active || n.run >= 8) { n.active = true; n.run = 0; n.quiet = now }
				else { n.run = 0; continue }
				if (n.active) n.extra += travel - k * n.step
			}
			const owe = n.extra - n.done
			if (n.dir && owe * n.dir <= 0) scShadowNudgeEnd(at, n, now)
			else if (!n.dir && Math.abs(owe) > 3) {
				const p = root.scTr("/Engine/Deck" + d + "/Track/Nudge" + (owe > 0 ? "Forward" : "Backward"))
				if (p) {
					if (scShadowBent && scShadowBent.at === at) scShadowBendEnd()
					p.state = true
					n.prop = p; n.dir = owe > 0 ? 1 : -1
					at.nudgeUntil = now + 2000
					if (root.scShadowDebug) root.scShadowDbg({deck: Number(d), act: "nudge", extra: n.extra, done: n.done})
				}
			} else if (!n.dir && now - n.quiet > 500 && Math.abs(owe) < 1) { n.extra = n.done = 0; n.active = false }
		}
		if (!live) scShadowNudgeTimer.stop()
	}
	// The source's loop on its shadow deck (L4-2). Stock places a loop only at the playhead (LoopIn,
	// LoopOut, AutoLoop; CurrentLoopIn/OutPosition and LoopEnableState do not take writes), and a loop
	// pressed a frame off would drift a frame each pass. So the deck turns at the source's loop out by
	// one seek, by the sample the source does, not when an update shows the source back at the loop in
	// (up to 200 ms past it). The nudge fast path stays on inside a loop: each turn starts it anew.
	Timer { id: scShadowLoopTimer; interval: 16; repeat: true; onTriggered: root.scShadowLoopTick() }
	function scShadowLoopTick() {
		let live = false
		for (const d in scShadowAt) {
			const at = scShadowAt[d], lp = at.loop, l = at.line
			if (!lp || !at.ready || !at.sourcePlaying || at.scratch || scShadowDisplayOnly || !l || !l.play.state || !(l.sr.value > 0)) continue
			live = true
			// TrackPosition moves a block of audio at a time (35 ms on a JP07): carry it on from its last step.
			const raw = l.pos.unnormalized / l.sr.value * 1000, now = Date.now()
			if (raw !== at.loopRaw) { at.loopRaw = raw; at.loopRawAt = now }
			const pos = raw + (now - at.loopRawAt) * at.rate
			// Half a tick early: it lands within 8 ms either side of the source's turn.
			if (pos >= lp.out - 8 * at.rate && pos < lp.out + 1000 && now - at.seekAt >= 80) {
				// It lands where the source's line is (carried round its loop), not on its own phase:
				// a frame lost each pass would add up.
				const src = lp.pos + (now - lp.at) * at.rate
				root.scShadowSeek(Number(d), at, src > lp.out ? lp.in + (src - lp.in) % (lp.out - lp.in) : lp.in + pos - lp.out)
				if (root.scShadowDebug) root.scShadowDbg({deck: Number(d), act: "loop", posMs: Math.round(pos), out: lp.out})
			}
		}
		if (!live) scShadowLoopTimer.stop()
	}
	function scShadowNudgeDrop(at, now) {
		if (at.nudge && at.nudge.dir) scShadowNudgeEnd(at, at.nudge, now)
		at.nudge = undefined
	}
	function scShadowNudgeEnd(at, n, now) {
		if (n.prop) n.prop.state = false
		n.prop = null; n.dir = 0
		at.env = undefined; at.fine = undefined; at.nudgeUntil = now + 2000
	}
	// Scratch follow, one step a frame. The source's playhead is stock's mirror (scShadowMirror)
	// and, until that runs or without Engine Link (a CDJ), our own update. The deck is moved with
	// jog ticks: 20 a track ms on a JP07, playing or paused, at 44.1 and 48 kHz, for 5 to 16000
	// ticks a frame (measured: 50x). It reports its position ~40 ms late, 29 times a second: steering
	// by that report at 35 ticks a ms overshot every stroke (a +-160 ms scratch drew +-800 ms,
	// a third of the time the wrong way). So the frames keep their own position, on the line
	// between the source's last two samples: one sample behind, at the speed the source had,
	// and nowhere it has not been (carried on from its newest sample at once, a stroke's end
	// drew 40 ms too far). A late sample is waited for half a sample longer on that line, then
	// the deck rests there; when the sample comes the deck is slowed, never turned back. The
	// mirror arrives once a period, which the frames only see to 16 ms: its speed is the travel
	// over the period itself. The report only trims what the ticks did not do, once the deck is
	// slow enough for it to tell.
	// A whip of the platter runs past 20x. Up to 60x over the time a sample spans (a stalled frame
	// misses one) it is motion like any other, the jog's: the seek is for a cue under the hand and
	// a copy 2 s off. (At 500 ms a sample it took every sample past 14x for a jump: the copy stood,
	// and went by 4 seeks a second.)
	Timer {
		id: scShadowScratchTimer
		interval: 16; repeat: true
		onTriggered: {
			const now = Date.now()
			for (let d = 1; d <= 4; d++) {
				const at = root.scShadowAt[d]
				if (!at || !at.scratch || !at.scratchMove) continue
				const posMs = at.scratchPosition.unnormalized / at.sampleRate * 1000
				// -1 until the stream runs. That, a read that fails or anything else that is no position: our own update.
				let raw = -1
				try { if (at.scratchMirror) raw = at.scratchMirror.value } catch (err) {}
				const live = typeof raw === "number" && isFinite(raw) && raw >= 0
				if (!at.scratchOwn) {
					at.scratchX = posMs; at.scratchRem = 0; at.scratchPeriod = 35; at.scratchPace = 0; at.scratchFrame = now
					at.scratchOwn = {}; at.scratchMir = {}; at.scratchWas = 0; at.scratchHold = 0; at.scratchLive = live
				}
				root.scShadowScratchLine(at, at.scratchOwn, at.scratchPush, at.scratchPushAt, now, false)
				if (live) {
					root.scShadowScratchLine(at, at.scratchMir, raw / at.sampleRate * 1000, now, now, true)
					// Back in the middle of a scratch, the mirror leads again once it has told a speed.
					if (at.scratchMir.span) at.scratchLive = true
				} else {
					// Our own update tells where the source was 40-80 ms before the mirror did: the deck is ahead of
					// that line, and waits for it there (100 ms at most, should the source have stopped short of it).
					if (at.scratchLive) { at.scratchHold = now + 100; at.scratchWay = at.scratchWas }
					at.scratchLive = false; at.scratchMir.raw = undefined
				}
				const l = at.scratchLive ? at.scratchMir : at.scratchOwn
				if (root.scPausedShadowFollow) {
					at.feedMs = l.src; at.feedAt = l.seen
					root.scShadowFeed(d, at, at, l.vel || 0)
					continue
				}
				const vel = l.vel, dt = Math.max(1, Math.min(50, now - at.scratchFrame))
				at.scratchFrame = now
				const target = l.src + vel * (Math.min(now - l.seen, l.span * 1.5) - l.span)
				const joining = !at.scratchLive && now < at.scratchHold, ahead = joining && (target - at.scratchX) * (vel || at.scratchWay) < 0
				at.drift = target - posMs
				if (root.scShadowDebug) root.scShadowDbg({deck: d, act: "scratch-frame", posMs: posMs, target: target, drift: at.drift, link: live})
				if (!ahead && Math.abs(target - at.scratchX) > 2000 + Math.abs(vel) * 100) {
					// Too far for the jog (a jump, or a deck that was not on the source): one seek, 4 a second at most.
					// A frame late in a whip is a sample of the source's own speed behind: that is not far.
					if (now - at.seekAt >= 250) { root.scShadowSeek(d, at, target); at.scratchX = target; at.scratchRem = 0 }
					continue
				}
				// The frame that first sees a turn carries no speed: the line went the old way for part of it.
				let step = vel * at.scratchWas < 0 ? 0 : vel * dt
				at.scratchWas = vel
				step += (target - at.scratchX - step) * 0.25
				if (step * vel < 0 || ahead) step = 0
				else if (joining && Math.abs(step) > Math.abs(target - at.scratchX)) step = target - at.scratchX // onto that line, not past it
				step = Math.max(-800, Math.min(800, step)) // no frame sends more than the jog was measured at
				at.scratchX += step
				// The report is up to 80 ms old, and knows nothing of this frame's ticks or the last one's: it says
				// what the ticks did only once the deck has been slow for a while. (It can be 3 ms older still: 1 ms
				// of track at 3.5x, but 11 ms past the stop of a whip at 24x. Past 10x it gets 100 ms; below, where
				// every scratch recorded ran (5.6x at most), the 80 a scratch was tuned with.)
				at.scratchPace = Math.max(Math.abs(step) / dt, at.scratchPace * 0.9)
				const slip = posMs - at.scratchX, tol = 3 + at.scratchPace * (at.scratchPace > 10 ? 100 : 80)
				// For a frame or two after a seek the report is still where the deck was before it (measured).
				if (Math.abs(slip) > tol && now - at.seekAt > 100) step = Math.max(-800, Math.min(800, step - (slip - (slip > 0 ? tol : -tol)) * 0.15))
				const ticks = Math.round(step * 20 + at.scratchRem)
				at.scratchRem += step * 20 - ticks
				if (ticks > 0) at.scratchMove.incValue(ticks, 0, 0, false, true, 0)
				else if (ticks < 0) at.scratchMove.decValue(-ticks, 0, 0, false, true, 0)
			}
		}
	}
	// One source's line l through its last two samples. The mirror and our own update each keep their
	// own: they tell different times, and one's sample after the other's read as a stroke back.
	function scShadowScratchLine(at, l, src, seen, now, mirror) {
		if (l.raw === undefined) {
			l.raw = l.src = src; l.seen = seen; l.vel = l.span = 0
		} else if (src !== l.raw) {
			const gap = seen - l.seen
			if (mirror && gap >= 20 && gap <= 60) at.scratchPeriod += (gap - at.scratchPeriod) * 0.05
			// After a rest the travel is one sample's; a cue or needle drop under the hand (faster than 60x) is no speed.
			const span = !l.span ? at.scratchPeriod : mirror ? Math.max(1, Math.round(gap / at.scratchPeriod)) * at.scratchPeriod : Math.max(20, Math.min(60, gap))
			l.span = Math.abs(src - l.raw) > span * 60 ? 0 : span
			l.vel = l.span ? (src - l.raw) / span : 0
			l.raw = l.src = src; l.seen = seen
		} else if (l.vel && (now - l.seen > l.span * 1.5 || Math.abs(l.vel) * (now - l.seen - l.span) > 60)) {
			// It rests where that line took the deck: half a sample past the newest one, and 60 ms of track
			// at most (what a scratch at 3.5x runs on; a whip stopped dead ran on 350 ms and came back).
			l.src += Math.max(-60, Math.min(60, l.vel * l.span * 0.5)); l.vel = l.span = 0
		}
	}
	function scShadowScratchRelease(d, at) {
		if (!at || !at.scratch) return
		const tc = root.scTr("/Engine/Deck" + d + "/ExternalScratchWheelTouch")
		const en = root.scTr("/Engine/Deck" + d + "/ExternalScratchWheelScratchEnable")
		if (tc && at.scratchTouch !== undefined && !!tc.state !== at.scratchTouch) tc.state = at.scratchTouch
		if (en && at.scratchEnable !== undefined && !!en.state !== at.scratchEnable) en.state = at.scratchEnable
		at.scratch = false; at.scratchTouch = undefined; at.scratchEnable = undefined
		let active = false
		for (let n = 1; n <= 4; n++) if (scShadowAt[n] && scShadowAt[n].scratch) active = true
		if (!active) scShadowScratchTimer.stop()
		at.env = undefined; at.fine = undefined; at.over = 0; at.wide = false
	}
	// Asks Engine for the source's track on shadow deck d. Engine answers nothing,
	// so scShadowHolds reads back what the deck holds and asks again.
	function scShadowLoad(d, at, e, now) {
		scShadowScratchRelease(d, at)
		if (((scShadowEngineMask >> d) & 1) === 0) return
		// Lock Playing Deck refuses a load onto a playing deck, and no other track
		// may play under the source's name: stop first, and ask again soon.
		const ps = root.scTr("/Engine/Deck" + d + "/PlayState"), play = root.scTr("/Engine/Deck" + d + "/Play")
		const playing = !!(ps && ps.state)
		if (playing && play) play.state = false
		// Stock handles this URL like a file dropped on a deck: it leaves the browser.
		// A live peer is polled even when paused; the next poll carries its latest track.
		at.pendingLoad = root.scBrowserVisible() || root.dialogOpen
		if (at.pendingLoad) { at.ready = false; return }
		root.scTr("/Client/Librarian/AddToDatabaseAndLoadToDeck" + d).url = "file://" + encodeURI(e.path)
		at.loads = (at.loads || 0) + 1
		at.tries = (at.tries || 0) + 1
		at.askedAt = now
		at.loadUntil = now + 1200
		at.retryAt = now + (playing ? 1500 : Math.min(30000, 3000 << Math.min(at.tries - 1, 4)))
		at.held = false
		at.ready = false
		if (root.scShadowDebug) root.scShadowDbg({deck: d, act: "load", path: e.path, id: at.id, loads: at.loads, tries: at.tries, why: at.why || ""})
	}
	// Why Engine's track on shadow deck d is not the source's (e), "" when it is.
	// Engine changes a deck's track without us: Continue loads the next one when a
	// deck plays out, a load can be refused or fail, two quick loads can finish in
	// the other order. The file Engine names decides; when Engine names none or
	// another, the track's length does, then title and BPM together. A title or
	// BPM alone does not: Engine's analysis of a copy, a CDJ's rekordbox title and
	// half or double tempo differ on the same audio.
	function scShadowWrong(d, e) {
		const g = p => root.scTr("/Engine/Deck" + d + p) || scShadowEmptyObject
		if (!g("/Track/SongLoaded").state) return "empty"
		const nfc = v => v.normalize ? v.normalize("NFC") : v
		// Engine names the file by volume ("net://<id>/<volume>/<path>"): compare below the mount point.
		const parts = String(e.path).split("/").filter(v => v !== "")
		const tail = nfc("/" + parts.slice(Math.max(Math.min(2, parts.length - 1), parts.length - 3)).join("/"))
		const name = g("/Track/TrackNetworkPath").string || g("/Track/TrackUri").string || ""
		let plain = name
		try { plain = decodeURIComponent(name) } catch (err) {}
		const file = name === "" ? 0 : nfc(name).endsWith(tail) || nfc(plain).endsWith(tail) ? 1 : -1
		if (file > 0) return ""
		const sr = g("/Track/SampleRate").value, len = g("/Track/TrackLength").unnormalized
		const length = e.durationMs > 0 && sr > 0 && len > 0 ? (Math.abs(len / sr * 1000 - e.durationMs) <= 2000 ? 1 : -1) : 0
		const heldTitle = g("/Track/SongName").string || g("/Track/TrackName").string || ""
		const title = e.title && heldTitle ? (e.title === heldTitle ? 1 : -1) : 0
		const ob = g("/OriginalBPM").unnormalized
		const ratio = e.bpm > 0 && ob > 0 ? e.bpm / ob : 0
		const bpm = ratio > 0 ? ([1, 2, 0.5].some(k => Math.abs(ratio / k - 1) <= 0.03) ? 1 : -1) : 0
		if (length < 0) return "length"
		// Another name: the same audio only when the length agrees and the title does not differ.
		if (file < 0 && !(length > 0 && title >= 0)) return "file"
		if (title < 0 && bpm < 0) return "title"
		return ""
	}
	// True once Engine holds the source's track on shadow deck d; only then is the
	// deck steered. Checked again when the track's length changes and every second
	// (strings), so a track Engine swapped in later is found and loaded again.
	function scShadowHolds(d, at, e, now) {
		if (((scShadowEngineMask >> d) & 1) === 0 || now < at.loadUntil) return false
		const len = (root.scTr("/Engine/Deck" + d + "/Track/TrackLength") || scShadowEmptyObject).unnormalized
		if (at.held && len === at.len && now - at.heldAt < 1000) return true
		// Engine is still loading (a long file, a slow drive): asking again would start it over.
		if ((root.scTr("/Engine/Deck" + d + "/Track/SongLoading") || scShadowEmptyObject).state && now - at.askedAt < 60000) {
			at.ready = false
			return false
		}
		const why = root.scShadowWrong(d, e)
		if (why === "") {
			at.held = true; at.heldAt = now; at.len = len; at.tries = 0; at.why = ""
			return true
		}
		const ps = root.scTr("/Engine/Deck" + d + "/PlayState"), play = root.scTr("/Engine/Deck" + d + "/Play")
		if (why !== "empty" && ps && ps.state && play) play.state = false
		// It was ours until now (Engine swapped it): load at once. Else Engine may
		// still be loading: ask again after 3, 6, 12, 24, then every 30 s.
		if (at.held || now >= at.retryAt) {
			at.why = why
			root.scShadowLoad(d, at, e, now)
		}
		at.ready = false
		return false
	}
	// Continue (Engine's AutoPlay) loads and plays the next track when a deck plays
	// out, on a shadow deck too; a seek to the source's end position then ended
	// that one as well, and so on through the list. With Continue on, a shadow
	// deck stops 700 ms short of its end. True while it is parked there.
	function scShadowEndGap() {
		const p = root.scTr("/Client/Preferences/Profile/Application/AutoPlay")
		return p && p.state ? 700 : 0
	}
	function scShadowEnd(d, at, e, now) {
		const gap = root.scShadowEndGap()
		if (!gap) return false
		const g = p => root.scTr("/Engine/Deck" + d + p) || scShadowEmptyObject
		const sr = g("/Track/SampleRate").value, len = g("/Track/TrackLength").unnormalized
		if (!(sr > 0 && len > 0)) return false
		const endMs = len / sr * 1000 - gap
		const target = e.positionMs + (e.playing && e.at ? Math.max(0, now - e.at) * scShadowRate(e) : 0)
		const posMs = g("/Track/TrackPosition").unnormalized / sr * 1000
		const local = !!g("/PlayState").state
		if (target < endMs && !(local && posMs >= endMs)) return false
		if (local) g("/Play").state = false
		if (target < endMs) return false // ran ahead of the source: stopped, and scShadowApply lines it up again
		if (Math.abs(posMs - endMs) > 50 && now - at.seekAt >= 200) root.scShadowSeek(d, at, endMs)
		return true
	}
	// The shadow deck's fader at pitch percent, in the source's SpeedRange (want:
	// one of Engine's own entries) so the header reads the same. No range sent (a
	// CDJ) or a pitch beyond it: the range (8 % by default) is widened first, or
	// +11.1 % (a synced 126 BPM track at 140) stuck at +8 %.
	function scShadowSpeed(d, pitch, want) {
		if (((scShadowEngineMask >> d) & 1) === 0) return
		const pRange = root.scTr("/Engine/Deck" + d + "/SpeedRange"), pSpeed = root.scTr("/Engine/Deck" + d + "/Speed")
		if (!pRange || !pSpeed) return
		let range = parseFloat(pRange.string) || 8
		if (pRange.entries) {
			let i = want > 0 && Math.abs(pitch) <= want ? pRange.entries.findIndex(v => parseFloat(v) === want) : -1
			if (i < 0 && Math.abs(pitch) > range - 0.2) {
				i = pRange.entries.findIndex(v => parseFloat(v) >= Math.abs(pitch) + 0.2)
				if (i < 0) i = pRange.entries.length - 1
			}
			if (i >= 0 && parseFloat(pRange.entries[i]) !== range) {
				pRange.index = i
				range = parseFloat(pRange.string) || range
			}
		}
		const speed = Math.max(0, Math.min(1, 0.5 + pitch / (2 * range)))
		if (Math.abs(pSpeed.value - speed) * 2 * range > 0.002) pSpeed.value = speed
	}
	// Debug telemetry (debug_telemetry=1 or /tmp/enginex-debug, told by GET /shadow):
	// the receiver's decisions, posted in batches to Go's ring and log.
	property bool scShadowDebug: false
	property var scShadowDbgBuf: []
	property real scShadowDbgAt: 0
	function scShadowDbg(o) {
		o.t = Date.now()
		if (scShadowDbgBuf.length < 400) scShadowDbgBuf.push(o)
	}
	function scShadowDbgFlush(now) {
		if (!scShadowDbgBuf.length || now - scShadowDbgAt < 500) return
		scShadowDbgAt = now
		const x = new XMLHttpRequest()
		x.open("POST", "http://127.0.0.1:8080/v1/enginex/debug/shadow")
		x.send(JSON.stringify(scShadowDbgBuf))
		scShadowDbgBuf = []
	}
	// The source's hot cues and CUE point (track samples), set through Engine's
	// own deck properties: Engine shows them on the waveform, the overview and
	// the pads, and stores them itself. Nothing else may write its m.db (it
	// holds it with an exclusive lock and its own page cache; a write broke it).
	function scShadowCues(d, at, e, now) {
		if (((scShadowEngineMask >> d) & 1) === 0) return
		if (!Array.isArray(e.cues)) return // a CDJ: no cues sent
		const sig = JSON.stringify(e.cues) + "/" + e.cuePos
		if (sig === at.cueSig && (at.cuePasses || 0) >= 2) return
		if (now < (at.cueAt || 0) + (sig === at.cueSig ? 1200 : 250)) return
		at.cueAt = now
		at.cuePasses = sig === at.cueSig ? (at.cuePasses || 0) + 1 : 1
		at.cueSig = sig
		const t = p => root.scTr("/Engine/Deck" + d + "/Track/" + p)
		const want = {}
		for (const c of e.cues)
			if (c && c.i >= 1 && c.i <= 8 && isFinite(c.p) && c.p >= 0) want[c.i] = c
		for (let i = 1; i <= 8; i++) {
			const q = "QuickCue" + i, w = want[i], has = !!t(q + "Exists").state
			if (!w) {
				if (has) scPress("/Engine/Deck" + d + "/Track/DeleteQuickCue" + i)
				continue
			}
			if (!has || Math.abs(t(q + "Position").value - w.p) > 0.5) t(q + "SetPosition").value = w.p
			const n = String(w.n || "").slice(0, 64)
			if (t(q + "Name").string !== n) t(q + "Name").string = n
			if (/^#[0-9a-f]{6,8}$/i.test(w.c || "") && String(t(q + "Color").color) !== w.c) t(q + "Color").color = w.c
		}
		if (isFinite(e.cuePos) && e.cuePos >= 0 && Math.abs(t("CuePosition").value - e.cuePos) > 0.5) t("CuePosition").value = e.cuePos
	}
	// The shadow deck's grid is Engine's own analysis of the copy. A whole beat
	// off (another downbeat) is fixed with Engine's OffsetPhase buttons, one
	// press per check: Forward moves BeatNumber back by one (measured on a
	// JP07). Part of a beat has no control short of the on-screen grid editor.
	function scShadowBeat(d, at, e, drift, now) {
		if (((scShadowEngineMask >> d) & 1) === 0) return
		if ((at.beatTries || 0) >= 4 || !(e.bpm > 0) || e.beat === undefined || Math.abs(drift) > 15 || now < (at.beatAt || 0)) return
		const local = (root.scTr("/Engine/Deck" + d + "/BeatNumber") || {}).unnormalized
		// Before the first grid marker BeatNumber is below 0: no bar phase there. A CUE set in a
		// rekordbox intro shifted the copy by a beat off the main deck, or spent this one calibration.
		if (!(e.beat >= 0) || !(local >= 0)) return
		const k = ((Math.round(e.beat - local) % 4) + 4) % 4
		const step = k === 3 ? -1 : k
		if (!step) {
			at.beatTries = 4
			return
		}
		scPress("/Engine/Deck" + d + "/Track/OffsetPhase" + (step > 0 ? "Backward" : "Forward"))
		at.beatTries = (at.beatTries || 0) + 1
		at.beatAt = now + 600
	}
	function scShadowSeek(d, at, ms) {
		at.landing = undefined
		if (((scShadowEngineMask >> d) & 1) === 0) return
		const g = p => root.scTr("/Engine/Deck" + d + p)
		const sr = g("/Track/SampleRate").value, len = g("/Track/TrackLength").unnormalized
		if (!(sr > 0 && len > 0)) return
		const lenMs = len / sr * 1000
		const target = Math.max(0, Math.min(ms, lenMs - root.scShadowEndGap()))
		g("/Track/SetSongPosition").value = target / lenMs
		at.seekAt = Date.now()
		at.env = undefined
		return target
	}
	// Stock's own mirror of the other player's playheads. Its Engine's BeatInfo stream, which
	// stock switches on for Instant Doubles between players, puts each of its decks' positions
	// (track samples, -1 until it runs) into /Engine/BeatInfoSenderControl/<its id>/
	// PositionInSamples<N> every third audio block: 34.8 ms on a JP07, exact through a scratch
	// and ~40 ms ahead of our own update (measured between two JP07). It starts 140 ms after the
	// switch, so it stays on while a deck of that player is held (under 1 % of EMain), checked
	// once a second: Engine switches it off itself when that player goes away and comes back.
	// at.mirror is the player this slot keeps it on for: it outlives the slot's next load, which
	// is not held yet when that player goes away.
	// No RemoteState/Register, whose subscription blocked the Librarian when the player went off.
	function scShadowMirror(d, at, now) {
		if (at.mirror === at.link && now - (at.mirrorAt || 0) < 1000) return
		if (at.mirror !== at.link) scShadowMirrorOff(d, at.mirror) // the slot went to another player's track
		at.mirror = at.link; at.mirrorAt = now
		const on = at.link ? root.scTr("/Engine/BeatInfoSenderControl/" + at.link + "/Enabled") : null
		if (on && !on.state) on.state = true
	}
	// Off again, once no other slot keeps that player's mirror.
	function scShadowMirrorOff(d, link) {
		if (!link) return
		for (const n in scShadowAt) if (Number(n) !== d && scShadowAt[n].mirror === link) return
		const on = root.scTr("/Engine/BeatInfoSenderControl/" + link + "/Enabled")
		if (on && on.state) on.state = false
	}
	// Engine Link already mirrors the other Engine's properties here, within a
	// few ms of that Engine changing them (measured: our own update arrives
	// 60-130 ms later, two GUI-thread XHR hops). So play/stop and the CUE LED
	// come from Engine Link; positions, jumps and pitch still from our updates.
	// Register takes one path per event-loop turn: one path per update.
	property var scShadowLinks: ({})
	function scShadowLink(d, uuid) {
		if (((scShadowEngineMask >> d) & 1) === 0) return
		const k = uuid + d, n = scShadowLinks[k] || 0
		const paths = ["/Engine/Deck" + d + "/PlayState", "/Engine/Deck" + d + "/Track/CueLEDState"]
		if (n >= paths.length) return
		const reg = Planck.getProperty("/RemoteState/" + uuid + "/Register")
		if (!reg || !reg.translator) return
		reg.translator.string = paths[n]
		const p = Planck.getProperty("/RemoteState/" + uuid + "/RemoteProperties" + paths[n])
		if (!p || !p.translator) return
		scShadowLinks[k] = n + 1
		const kind = n ? "cue" : "play"
		p.translator.stringChanged.connect(() => root.scShadowLinkEdge(d, uuid, kind, p.translator.string))
	}
	function scShadowLinkEdge(d, uuid, kind, json) {
		if (((scShadowEngineMask >> d) & 1) === 0) return
		const at = scShadowAt[d]
		if (!at || !at.ready || at.link !== uuid) return
		let on
		try { on = !!JSON.parse(json).state } catch (err) { return }
		const g = p => root.scTr("/Engine/Deck" + d + p)
		const now = Date.now()
		const local = !!g("/PlayState").state
		if (kind === "cue") {
			at.linkCueOff = on ? 0 : now
			if (!on && at.preview && local) { // CUE released after a preview
				g("/Play").state = false
				if (at.pausedAt !== undefined) scShadowSeek(d, at, at.pausedAt)
				at.target = at.pausedAt
				at.check = now + 60
				at.preview = false
				at.cmd = false
				at.cmdUntil = now + 250
			}
			return
		}
		at.linkAt = now
		at.linkPS = on
		if (on === local) return
		g("/Play").state = on
		at.cmd = on
		at.cmdUntil = now + 250
		at.target = null // the next update says where it stopped
	}
	function scRestartCall(query) {
		const prompt = PlanckGUI.views.prompts.post({
			type: Prompt.Warning,
			message: root.scT((Math.scI18n ? Math.scI18n.t("Перезапустить Engine? Воспроизведение остановится.") : "Перезапустить Engine? Воспроизведение остановится.")),
			options: Prompt.Cancel | Prompt.Ok
		})
		prompt.finished.connect(function(r) { if (r === Prompt.AcceptRole) scCall(query, function() { Planck.quit(QuitReasons.AnalyticsChange, false) }) })
	}
	property string scUpdateRepo: "Cd1s/EngineX-OS"
	// #79: only GET /v1/enginex/ui (loopback) carries these; shown in Settings -> About.
	property string scConsoleUrl: ""
	property string scAccessCode: ""
	property bool scRemoteAccess: false
	property string scRemoteAccessStatus: "stopped"
	property string scRemoteAccessUrl: ""
	property string scRemoteAccessError: ""
	function scTunnelApply(v) {
		if (!v) return
		scRemoteAccess = !!v.enabled
		scRemoteAccessStatus = String(v.status || "stopped")
		scRemoteAccessUrl = String(v.publicUrl || "")
		scRemoteAccessError = String(v.error || "")
	}
	function scTunnelToggle(next) {
		const x = new XMLHttpRequest()
		x.open("POST", "http://127.0.0.1:8080/v1/enginex/tunnel")
		x.setRequestHeader("Content-Type", "application/json")
		x.onreadystatechange = function() {
			if (x.readyState !== 4) return
			try {
				const v = JSON.parse(x.responseText)
				if (x.status === 200) { root.scTunnelApply(v); root.scCall("") }
				else if (v && v.error) { root.scRemoteAccessStatus = "error"; root.scRemoteAccessError = String(v.error) }
			} catch (e) {}
		}
		x.send(JSON.stringify({enabled: !!next}))
	}
	function scTunnelHost(u) {
		return String(u || "").split("://").pop().split("/")[0]
	}
	function scRemoteAccessLine() {
		if (!scRemoteAccess && scRemoteAccessStatus !== "error") return root.scT("Off")
		if (scRemoteAccessStatus === "running") {
			const host = scTunnelHost(scRemoteAccessUrl)
			return host ? root.scT("On") + " · " + host : root.scT("On")
		}
		if (scRemoteAccessStatus === "installing" || scRemoteAccessStatus === "starting")
			return root.scT("Starting…")
		if (scRemoteAccessStatus === "error")
			return scRemoteAccessError ? scRemoteAccessError : root.scT("Error")
		return scRemoteAccess ? root.scT("Starting…") : root.scT("Off")
	}
	// #148: home enginex-stemsd / remote Stems status from stems-lan.json.
	property var scLanStemsInfo: null
	property string scLanStems: ""
	function scLanStemsLine(st, lang) {
		void lang
		const host = st && st.online ? String(st.hostname || st.endpoint || "") : ""
		if (!host) return scT("On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.")
		const en = scLang === "en"
		// #238: only the neural model is worth leaving the deck for. A service without it
		// offers hpss (so did every service that does not name its backend), and
		// stems-processor then separates on the deck: the line says which one is used.
		if (st.backend === "htdemucs") return scT("High-quality stems:") + (en ? " " : "") + host + " (htdemucs)"
		return scT("On-deck stems (basic quality): %1 only offers hpss, which is not used.").replace("%1", () => host) + (en ? " " : "") + scT("For high-quality stems, that computer needs the htdemucs model.")
	}
	property string scUpdateText: ""
	property bool scBroadcastOn: false
	property bool scUpfaderEcho: false
	readonly property bool scHasCrossfaderReverse: true && scHasMixer && !scIsAZ04
	readonly property var scCrossfaderReverse: scHasCrossfaderReverse ? scTr("/Engine/Mixer/CrossfaderReverse") : null
	readonly property var scCrossfaderPosition: scCrossfaderReverse ? scTr("/Engine/Mixer/CrossfaderPosition") : null
	function scSetCrossfaderReverse(on) {
		const reverse = scCrossfaderReverse, position = scCrossfaderPosition
		if (!reverse || typeof reverse.state !== "boolean" || reverse.state === on
			|| !position || typeof position.unnormalized !== "number") return false
		reverse.state = on
		// Engine updates the gains on a position write, even with the fader at rest.
		position.unnormalized = position.unnormalized
		return true
	}
	property string scLastBroadcastTrack: ""
	property bool scDualColumn: false
	property bool scTracklistWaveform: true
	property bool scCueCountdown: true
	property int scBpmDecimals: 2
	property int scSyncGuardPct: 0
	property bool scSwapLoopOrder: false
	property bool scReverseJogLeft: false
	property bool scReverseJogRight: false
	property bool scReverseJogSynced: false
	readonly property var scReverseJogProps: [
		Planck.createProperty("EngineXJogInvertLeft", false, 1),
		Planck.createProperty("EngineXJogInvertRight", false, 1),
		Planck.createProperty("EngineXJogInvertReady", false, 1)]
	readonly property var scReverseJogLeftProp: scReverseJogProps && Planck.getProperty("/GUI/Scripted/EngineXJogInvertLeft")
	readonly property var scReverseJogRightProp: scReverseJogProps && Planck.getProperty("/GUI/Scripted/EngineXJogInvertRight")
	readonly property var scReverseJogReadyProp: scReverseJogProps && Planck.getProperty("/GUI/Scripted/EngineXJogInvertReady")
	function scSyncReverseJog(ready) {
		const pL = scReverseJogLeftProp && scReverseJogLeftProp.translator ? scReverseJogLeftProp : Planck.getProperty("/GUI/Scripted/EngineXJogInvertLeft")
		const pR = scReverseJogRightProp && scReverseJogRightProp.translator ? scReverseJogRightProp : Planck.getProperty("/GUI/Scripted/EngineXJogInvertRight")
		const pReady = scReverseJogReadyProp && scReverseJogReadyProp.translator ? scReverseJogReadyProp : Planck.getProperty("/GUI/Scripted/EngineXJogInvertReady")
		if (!(pL && pL.translator && pR && pR.translator)) {
			scReverseJogSynced = false
			return
		}
		pL.translator.state = scHasJogWheel && scReverseJogLeft
		pR.translator.state = scHasJogWheel && scReverseJogRight
		if (ready && pReady && pReady.translator) {
			pReady.translator.state = true
			scReverseJogSynced = true
		} else {
			scReverseJogSynced = false
		}
	}
	Timer {
		interval: 250; running: root.scUiLoaded && !root.scReverseJogSynced; repeat: true
		onTriggered: root.scSyncReverseJog(true)
	}
	readonly property var scPerfLibPropRef: Planck.createProperty("EngineXPerfLibVisible", false, 1)
	readonly property var scPerfLibStateProp: scPerfLibPropRef && Planck.getProperty("/GUI/Scripted/EngineXPerfLibVisible")
	readonly property var scPerfViewCtrl: typeof PlanckGUI !== "undefined" && PlanckGUI && PlanckGUI.views ? PlanckGUI.views.performanceViewController : null
	readonly property bool scPerfLibShown: !!(scPerfViewCtrl && scPerfViewCtrl.visible && scPerfViewCtrl.libraryView && scPerfViewCtrl.libraryView.visible)
	property bool scPerfLibSynced: false
	function scSyncPerfLib() {
		const p = scPerfLibStateProp && scPerfLibStateProp.translator ? scPerfLibStateProp : Planck.getProperty("/GUI/Scripted/EngineXPerfLibVisible")
		if (!p || !p.translator) { scPerfLibSynced = false; return }
		p.translator.state = scPerfLibShown
		scPerfLibSynced = true
	}
	onScPerfLibShownChanged: scSyncPerfLib()
	Timer {
		interval: 250; running: !root.scPerfLibSynced; repeat: true; triggeredOnStart: true
		onTriggered: root.scSyncPerfLib()
	}
	property int scLedBrightness: 100
	property int scUIScale: 100
	property bool scStemsEqMode: false
	property bool scStemsEqApplied: false
	property bool scStemsEqWatched: false
	function scSyncStemsEqChannel(ch) {
		if (!scHasStemsEq || !scStemsEqMode) return
		const st = root.scTr("/Engine/Deck" + ch + "/Track/Stemmed")
		if (!st || !st.state) return
		const m = root.scTr("/Engine/Mixer/Channel" + ch + "/ChannelStrip/Mode")
		if (m && m.index !== 1) m.index = 1
	}
	function scWatchStemsEq() {
		if (scStemsEqWatched) return
		scStemsEqWatched = true
		for (let ch = 1; ch <= 4; ch++) {
			const c = ch
			const st = root.scTr("/Engine/Deck" + c + "/Track/Stemmed")
			if (st && st.stateChanged) st.stateChanged.connect(() => root.scSyncStemsEqChannel(c))
			const ld = root.scTr("/Engine/Deck" + c + "/Track/SongLoaded")
			if (ld && ld.stateChanged) ld.stateChanged.connect(() => { if (ld.state) root.scSyncStemsEqChannel(c) })
			root.scSyncStemsEqChannel(c)
		}
	}
	onScHasStemsEqChanged: {
		if (!scHasStemsEq && scStemsEqApplied) {
			scStemsEqApplied = false
			for (let ch = 1; ch <= 4; ch++) {
				const m = root.scTr("/Engine/Mixer/Channel" + ch + "/ChannelStrip/Mode")
				if (m) m.index = 0
			}
		}
	}
	onScStemsEqModeChanged: {
		if (!scHasStemsEq || (!scUiLoaded && !scStemsEqMode)) return
		scStemsEqApplied = true
		for (let ch = 1; ch <= 4; ch++) {
			const m = root.scTr("/Engine/Mixer/Channel" + ch + "/ChannelStrip/Mode")
			if (m) m.index = scStemsEqMode ? 1 : 0
		}
	}
	property bool scBeatJumpPads: false
	property bool scPitchBendBeatJump: false
	property bool scRestoreBpmOnUnsync: false
	// #289: the controller engine reads the setting from /GUI/Scripted/EngineXRestoreBpm (its
	// centre LED), written here on every change: instant, no poll field.
	property bool scRestoreBpmSynced: false
	readonly property var scRestoreBpmPropRef: Planck.createProperty("EngineXRestoreBpm", false, 1)
	readonly property var scRestoreBpmProp: scRestoreBpmPropRef && Planck.getProperty("/GUI/Scripted/EngineXRestoreBpm")
	function scSyncRestoreBpm() {
		const p = scRestoreBpmProp && scRestoreBpmProp.translator ? scRestoreBpmProp : Planck.getProperty("/GUI/Scripted/EngineXRestoreBpm")
		if (!p || !p.translator) { scRestoreBpmSynced = false; return }
		p.translator.state = scRestoreBpmOnUnsync
		scRestoreBpmSynced = true
	}
	onScRestoreBpmOnUnsyncChanged: scSyncRestoreBpm()
	Timer {
		interval: 250; running: !root.scRestoreBpmSynced; repeat: true; triggeredOnStart: true
		onTriggered: root.scSyncRestoreBpm()
	}
	property bool scBpmDecimalsSynced: false
	readonly property var scBpmDecimalsPropRef: Planck.createProperty("EngineXBpmDecimals", 0.0, 0)
	readonly property var scBpmDecimalsProp: scBpmDecimalsPropRef && Planck.getProperty("/GUI/Scripted/EngineXBpmDecimals")
	function scSyncBpmDecimals() {
		const p = scBpmDecimalsProp && scBpmDecimalsProp.translator ? scBpmDecimalsProp : Planck.getProperty("/GUI/Scripted/EngineXBpmDecimals")
		if (!p || !p.translator || !scUiLoaded) { scBpmDecimalsSynced = false; return }
		p.translator.value = scBpmDecimals === 2 ? 1.0 : 0.5
		scBpmDecimalsSynced = true
	}
	onScBpmDecimalsChanged: scSyncBpmDecimals()
	Timer {
		interval: 250; running: root.scUiLoaded && !root.scBpmDecimalsSynced; repeat: true; triggeredOnStart: true
		onTriggered: root.scSyncBpmDecimals()
	}
	property var scMixstreamFx: ["Echo", "Flanger", "Delay", "Phaser"]
	property bool scMixstreamSweepOpen: false
	property string scPioneerFx: "off"
	property string scFxTimeMode: "beats"
	property int scFxTimeMs: 500
	property bool scFxSelectorAvailable: false
	property bool scColorFxAvailable: false
	property bool scFxMasterBypassed: false
	readonly property bool scHasPxDelay: scFxSelectorAvailable
	// Offers this model's release image to EngineX's online updater.
	property ListModel scUpdateModel: ListModel {}
	property bool scUpdating: false
	Timer {
		id: scUpdatePollTimer
		interval: 500
		repeat: true
		running: root.scUpdating
		onTriggered: root.scFetchUpdate(false)
	}
	function scConfirmUpdate(ver) {
		if (scUpdating) return
		try {
			let msg = {
				id: "FirmwareUpdateAvailable",
				type: Prompt.Info,
				title: scT((Math.scI18n ? Math.scI18n.t("Обновить сейчас") : "Обновить сейчас")),
				options: [
					{text: scT("Remind Later"), role: Prompt.RejectRole},
					{text: scT("Update"), role: Prompt.AcceptRole}
				]
			}
			let p = PlanckGUI.views.prompts.post(msg)
			p.message = scT("New release available:") + " EngineX OS " + (ver || "")
			p.finished.connect(function(role) {
				if (role === Prompt.AcceptRole)
					root.scApplyUpdate()
			})
		} catch (e) {
			root.scApplyUpdate()
		}
	}
	function scApplyUpdate() {
		if (scUpdating) return
		scUpdating = true
		scUpdateText = scT("Updating…")
		if (scUpdateModel.count > 0) {
			scUpdateModel.setProperty(0, "isEnabled", false)
			scUpdateModel.setProperty(0, "buttonLabel", scT("Updating…"))
			scUpdateModel.setProperty(0, "downloadProgress", 0.05)
		}
		scFetchUpdate(true)
	}
	function scUpdateFailed(err) {
		try {
			PlanckGUI.views.prompts.post({
				type: Prompt.Warning,
				title: scT((Math.scI18n ? Math.scI18n.t("Не удалось обновить") : "Не удалось обновить")),
				message: scT(err),
				options: Prompt.Ok
			})
		} catch (e) {}
	}
	// EngineX checks its own GitHub repository, not Denon's firmware server.
	function scCheckUpdate() {
		if (scUpdating) return
		scUpdateText = scT("Checking GitHub…")
		scUpdateModel.clear()
		scFetchUpdate(false)
	}
	function scFetchUpdate(apply) {
		const x = new XMLHttpRequest()
		x.open("GET", "http://127.0.0.1:8080/v1/enginex/update" + (apply ? "?apply=1" : ""))
		x.onreadystatechange = function() {
			if (x.readyState !== 4) return
			if (x.status !== 200) {
				scUpdating = false
				scUpdateText = scT("GitHub unreachable")
				return
			}
			const v = JSON.parse(x.responseText)
			if (v.currentVersion && v.currentVersion !== "dev") scVersion = v.currentVersion
			const scWasUpdating = scUpdating
			scUpdating = !!v.updating
			scUpdateText = v.error ? scT(v.error) : v.updating ? scT("Updating…") + " " + Math.round((v.progress || 0.05) * 100) + "%" : v.updateAvailable ? scT("New release available:") + " " + v.latestVersion : scT("Up to date") + " (" + v.currentVersion + ")"
			// An update that failed (a release without a valid signature, a damaged download)
			// is told to the user in a prompt, not only in the small line of the About page.
			// "Update installed. Please reboot" also comes as an error text, with progress 1.
			if (scWasUpdating && !v.updating && v.error && !(v.progress >= 1)) scUpdateFailed(v.error)
			if (v.updateAvailable && v.downloadUrl) {
				const lbl = v.updating ? Math.round((v.progress || 0.05) * 100) + "%" : scT("Update")
				const prog = v.updating ? (v.progress || 0.05) : 0
				if (scUpdateModel.count < 1)
					scUpdateModel.append({ displayVersion: v.latestVersion, imageUrl: v.downloadUrl, buttonLabel: lbl, isEnabled: !v.updating, downloadProgress: prog })
				else {
					scUpdateModel.setProperty(0, "buttonLabel", lbl)
					scUpdateModel.setProperty(0, "isEnabled", !v.updating)
					scUpdateModel.setProperty(0, "downloadProgress", prog)
				}
			} else if (!v.updating) {
				scUpdateModel.clear()
			}
		}
		x.send()
	}
	property bool scPlayheadRestored: false
	// Engine resets this preference on every start, so settings.conf keeps it.
	function scKeepPlayhead(saved) {
		const p = Planck.getProperty("/Client/Preferences/PlayheadPosition")
		if (!p || !p.translator) return
		if (!scPlayheadRestored) {
			scPlayheadRestored = true
			if (saved > 0) p.translator.value = saved
		} else if (Math.abs(p.translator.value - saved) > 0.001) {
			scCall("playhead=" + p.translator.value)
		}
	}
	// On a 4-deck unit this deck's own pair (12 / 24) wins; root.decks is undefined in Engine 5.3.0.
	function scDeckList() {
		if (root.scFourDeckRole !== "") return root.scFourDeckRole.split("").map(c => parseInt(c)).filter(d => d >= 1 && d <= 4)
		return (root.decks && root.decks.length ? root.decks : [1, 2]).map(d => parseInt(d))
	}
	// #49: when isPlayer is cleared for the 4-deck layout, Engine binds /Engine/Deck1..4/Color
	// to PlayerColor1..4 (which default to white #ffffff on 1/2 and black #000000 on 3/4 on JP07)
	// instead of PlayerColor{N}{A,B}. Mirror the player's Layer A/B colours into the 4 deck slots.
	function scPlayerColorOf(tag) {
		const p = Planck.getProperty("/Client/Preferences/Profile/Application/PlayerColor" + tag)
		return p && p.translator ? p.translator.color : "transparent"
	}
	readonly property bool scPlayerColorsSynced: {
		if (!Config.device.isPlayer && root.scIsPlayerBoard && root.scFourDeckRole !== "") {
			const pp = Planck.getProperty("/Client/Preferences/Player")
			const pn = (pp && pp.translator && parseInt(pp.translator.string)) || 1
			const role = root.scFourDeckRole || (pn === 2 ? "24" : "13")
			const tags = {1: "1A", 2: "2A", 3: "1B", 4: "2B"}
			const dA = parseInt(role[0])
			const dB = role.length > 1 ? parseInt(role[1]) : 0
			if (dA >= 1 && dA <= 4) tags[dA] = pn + "A"
			if (dB >= 1 && dB <= 4) tags[dB] = pn + "B"
			for (let d = 1; d <= 4; d++) {
				const c = scPlayerColorOf(tags[d])
				const dp = Planck.getProperty("/Client/Preferences/Profile/Application/PlayerColor" + d)
				if (dp && dp.translator && dp.translator.color !== c) dp.translator.color = c
				const dc = Planck.getProperty("/Engine/Deck" + d + "/Color")
				if (dc && dc.translator && dc.translator.color !== c) dc.translator.color = c
			}
		}
		return true
	}
	property var scSources: []
	property var scLoggedIn: []
	property bool scTidalLoggedIn: false
	property bool scTidalSynthetic: false
	property string scScope: ""
	property string scRekordboxName: "" // the computer with rekordbox on Pro DJ Link, while there is one
	// The Sources list shows these in this order after the drives and Link sources:
	// the computer with rekordbox is a library on the link, so it comes before the services.
	readonly property var scServices: [
		{ id: "rekordbox", name: scRekordboxName ? "rekordbox (" + scRekordboxName + ")" : "rekordbox" },
		{ id: "tidal", name: "TIDAL" },
		{ id: "netease", name: scT("NetEase Cloud Music") },
		{ id: "spotify", name: "Spotify" },
		{ id: "deezer", name: "Deezer" },
		{ id: "soundcloud", name: "SoundCloud" },
		{ id: "beatport", name: "Beatport" },
		{ id: "applemusic", name: "Apple Music" }
	]
	// Keep inactive dictionaries as scalar JSON strings. Only the selected language
	// becomes a JS object/GC root; retain all spellings for live language switching.
	readonly property var scDicts: ({"en": "{\"24 Hour Clock\":\"24 Hour Clock\",\"24 小时制\":\"24 Hour Clock\",\"24 小時制\":\"24 Hour Clock\",\"Reloj de 24 horas\":\"24 Hour Clock\",\"4-Deck Waveform\":\"4-Deck Waveform\",\"四轨波形显示\":\"4-Deck Waveform\",\"四軌波形顯示\":\"4-Deck Waveform\",\"Forma de onda de 4 decks\":\"4-Deck Waveform\",\"About / Update\":\"About / Update\",\"关于 / 更新\":\"About / Update\",\"關於 / 更新\":\"About / Update\",\"Acerca de / Actualizar\":\"About / Update\",\"Account\":\"Account\",\"账号\":\"Account\",\"帳號\":\"Account\",\"Cuenta\":\"Account\",\"Added\":\"Added\",\"添加日期\":\"Added\",\"新增日期\":\"Added\",\"Añadido\":\"Added\",\"Album\":\"Album\",\"专辑\":\"Album\",\"專輯\":\"Album\",\"Álbum\":\"Album\",\"Are you sure you want to log out of your Engine DJ Profile?\":\"Are you sure you want to log out of your Engine DJ Profile?\",\"确定要退出 Engine DJ 账号吗？\":\"Are you sure you want to log out of your Engine DJ Profile?\",\"確定要登出 Engine DJ 帳號嗎？\":\"Are you sure you want to log out of your Engine DJ Profile?\",\"¿Seguro que deseas cerrar sesión de tu perfil Engine DJ?\":\"Are you sure you want to log out of your Engine DJ Profile?\",\"Assign Input to\":\"Assign Input to\",\"输入分配到\":\"Assign Input to\",\"輸入分配到\":\"Assign Input to\",\"Asignar entrada a\":\"Assign Input to\",\"Attenuation\":\"Attenuation\",\"衰减\":\"Attenuation\",\"衰減\":\"Attenuation\",\"Atenuación\":\"Attenuation\",\"Auto Connect\":\"Auto Connect\",\"自动连接\":\"Auto Connect\",\"自動連線\":\"Auto Connect\",\"Conexión automática\":\"Auto Connect\",\"Bass\":\"Bass\",\"低音\":\"Bass\",\"Graves\":\"Bass\",\"Battery Charging\":\"Battery Charging\",\"电池充电中\":\"Battery Charging\",\"電池充電中\":\"Battery Charging\",\"Cargando batería\":\"Battery Charging\",\"Battery Power\":\"Battery Power\",\"电池供电\":\"Battery Power\",\"電池供電\":\"Battery Power\",\"Alimentación por batería\":\"Battery Power\",\"Battery level is low\":\"Battery level is low\",\"电池电量低\":\"Battery level is low\",\"電池電量低\":\"Battery level is low\",\"Nivel de batería bajo\":\"Battery level is low\",\"Beat Grid Edit\":\"Beat Grid Edit\",\"节拍网格编辑\":\"Beat Grid Edit\",\"節拍網格編輯\":\"Beat Grid Edit\",\"Editar Beat Grid\":\"Beat Grid Edit\",\"Bluetooth\":\"Bluetooth\",\"蓝牙\":\"Bluetooth\",\"藍牙\":\"Bluetooth\",\"Bluetooth Device Volume\":\"Bluetooth Device Volume\",\"蓝牙设备音量\":\"Bluetooth Device Volume\",\"藍牙裝置音量\":\"Bluetooth Device Volume\",\"Volumen Bluetooth\":\"Bluetooth Device Volume\",\"BPM Decimals\":\"BPM Decimals\",\"BPM 小数位数\":\"BPM Decimals\",\"BPM 小數位數\":\"BPM Decimals\",\"Decimales de BPM\":\"BPM Decimals\",\"BPM Filter Tolerance\":\"BPM Filter Tolerance\",\"BPM 筛选容差\":\"BPM Filter Tolerance\",\"BPM 篩選容差\":\"BPM Filter Tolerance\",\"Tolerancia de filtro BPM\":\"BPM Filter Tolerance\",\"BPM Range\":\"BPM Range\",\"BPM 范围\":\"BPM Range\",\"BPM 範圍\":\"BPM Range\",\"Rango de BPM\":\"BPM Range\",\"CANCEL\":\"CANCEL\",\"取消\":\"Cancel\",\"CANCELAR\":\"CANCEL\",\"CLEAR\":\"CLEAR\",\"清除\":\"CLEAR\",\"BORRAR\":\"CLEAR\",\"CLOSE\":\"CLOSE\",\"关闭\":\"Dismiss\",\"關閉\":\"Dismiss\",\"CERRAR\":\"CLOSE\",\"Calibrate\":\"Calibrate\",\"校准\":\"Calibrate\",\"校準\":\"Calibrate\",\"Calibrar\":\"Calibrate\",\"Calibrate Crossfader\":\"Calibrate Crossfader\",\"校准交叉推子\":\"Calibrate Crossfader\",\"校準交叉推桿\":\"Calibrate Crossfader\",\"Calibrar crossfader\":\"Calibrate Crossfader\",\"Calibrating platter touch sensitivity\":\"Calibrating platter touch sensitivity\",\"正在校准转盘触摸灵敏度\":\"Calibrating platter touch sensitivity\",\"正在校準轉盤觸控靈敏度\":\"Calibrating platter touch sensitivity\",\"Calibrando sensibilidad táctil del plato\":\"Calibrating platter touch sensitivity\",\"Cancel\":\"Cancel\",\"Cancelar\":\"Cancel\",\"Change Storage Device\":\"Change Storage Device\",\"更换存储设备\":\"Change Storage Device\",\"更換儲存裝置\":\"Change Storage Device\",\"Cambiar dispositivo de almacenamiento\":\"Change Storage Device\",\"Clear Database\":\"Clear Database\",\"清空数据库\":\"Clear Database\",\"清空資料庫\":\"Clear Database\",\"Borrar base de datos\":\"Clear Database\",\"Clear Prepare list?\":\"Clear Prepare list?\",\"清空准备列表？\":\"Clear Prepare list?\",\"清空準備清單？\":\"Clear Prepare list?\",\"¿Borrar lista de preparación?\":\"Clear Prepare list?\",\"Clear Waveform/Cue/Loop data\":\"Clear Waveform/Cue/Loop data\",\"清除波形/Cue/Loop 数据\":\"Clear Waveform/Cue/Loop data\",\"清除波形/Cue/Loop 資料\":\"Clear Waveform/Cue/Loop data\",\"Borrar datos de forma de onda/Cue/Loop\":\"Clear Waveform/Cue/Loop data\",\"Close\":\"Close\",\"Cerrar\":\"Close\",\"Cloud\":\"Cloud\",\"云端\":\"Cloud\",\"雲端\":\"Cloud\",\"Nube\":\"Cloud\",\"Collection\":\"Collection\",\"曲库\":\"LIBRARY\",\"曲庫\":\"LIBRARY\",\"Colección\":\"Collection\",\"Comment\":\"Comment\",\"备注\":\"Comment\",\"備註\":\"Comment\",\"Comentario\":\"Comment\",\"Computer Mode\":\"Computer Mode\",\"电脑模式\":\"Computer Mode\",\"電腦模式\":\"Computer Mode\",\"Modo ordenador\":\"Computer Mode\",\"Confirm\":\"Confirm\",\"确认\":\"Confirm\",\"確認\":\"Confirm\",\"Confirmar\":\"Confirm\",\"Connect New Sources\":\"Connect New Sources\",\"连接新来源\":\"Connect New Sources\",\"連接新來源\":\"Connect New Sources\",\"Conectar nuevas fuentes\":\"Connect New Sources\",\"Connection\":\"Connection\",\"连接\":\"Connection\",\"連線\":\"Connection\",\"Conexión\":\"Connection\",\"Continue\":\"Continue\",\"连续播放\":\"Continue\",\"連續播放\":\"Continue\",\"Continuar\":\"Continue\",\"Cue Solo Mode\":\"Cue Solo Mode\",\"Cue 独听模式\":\"Cue Solo Mode\",\"Cue 獨聽模式\":\"Cue Solo Mode\",\"Modo Cue Solo\":\"Cue Solo Mode\",\"Current\":\"Current\",\"当前\":\"Current\",\"目前\":\"Current\",\"Actual\":\"Current\",\"Database is up to date.\":\"Database is up to date.\",\"数据库已是最新。\":\"Database is up to date.\",\"資料庫已是最新。\":\"Database is up to date.\",\"La base de datos está actualizada.\":\"Database is up to date.\",\"Database not found.\":\"Database not found.\",\"未找到数据库。\":\"Database not found.\",\"找不到資料庫。\":\"Database not found.\",\"Base de datos no encontrada.\":\"Database not found.\",\"Date\":\"Date\",\"日期\":\"Date\",\"Fecha\":\"Date\",\"Day Mode\":\"Day Mode\",\"日间模式\":\"Day Mode\",\"日間模式\":\"Day Mode\",\"Modo día\":\"Day Mode\",\"Decks\":\"Decks\",\"碟机\":\"PLAYER\",\"碟機\":\"PLAYER\",\"Decrease BPM\":\"Decrease BPM\",\"降低 BPM\":\"Decrease BPM\",\"Disminuir BPM\":\"Decrease BPM\",\"Default Beat Jump Size\":\"Default Beat Jump Size\",\"默认节拍跳跃长度\":\"Default Beat Jump Size\",\"預設節拍跳躍長度\":\"Default Beat Jump Size\",\"Tamaño de beat jump inicial\":\"Default Beat Jump Size\",\"Default Loop Size\":\"Default Loop Size\",\"默认 Loop 长度\":\"Default Loop Size\",\"預設 Loop 長度\":\"Default Loop Size\",\"Tamaño de loop inicial\":\"Default Loop Size\",\"Default Scratch Mode\":\"Default Scratch Mode\",\"默认搓碟模式\":\"Default Scratch Mode\",\"預設刷碟模式\":\"Default Scratch Mode\",\"Modo scratch predeterminado\":\"Default Scratch Mode\",\"Default Speed Range\":\"Default Speed Range\",\"默认变速范围\":\"Default Speed Range\",\"預設變速範圍\":\"Default Speed Range\",\"Rango de velocidad predeterminado\":\"Default Speed Range\",\"Device\":\"Device\",\"设备\":\"Devices\",\"裝置\":\"Devices\",\"Dispositivo\":\"Device\",\"Device Storage\":\"Device Storage\",\"设备存储\":\"Device Storage\",\"裝置儲存\":\"Device Storage\",\"Almacenamiento del dispositivo\":\"Device Storage\",\"Devices\":\"Devices\",\"Dispositivos\":\"Devices\",\"Display Album Art\":\"Display Album Art\",\"显示专辑封面\":\"Display Album Art\",\"顯示專輯封面\":\"Display Album Art\",\"Mostrar carátula\":\"Display Album Art\",\"Done\":\"Done\",\"完成\":\"DONE\",\"Hecho\":\"Done\",\"DONE\":\"DONE\",\"HECHO\":\"DONE\",\"Double BPM\":\"Double BPM\",\"BPM 翻倍\":\"Double BPM\",\"BPM 加倍\":\"Double BPM\",\"Doble de BPM\":\"Double BPM\",\"Download in progress\":\"Download in progress\",\"正在下载\":\"Downloading\",\"正在下載\":\"Downloading\",\"Descarga en curso\":\"Download in progress\",\"Download Interrupted\":\"Download Interrupted\",\"下载已中断\":\"Download Interrupted\",\"下載已中斷\":\"Download Interrupted\",\"Descarga interrumpida\":\"Download Interrupted\",\"Eject\":\"Eject\",\"弹出\":\"Eject\",\"退出\":\"Eject\",\"Expulsar\":\"Eject\",\"Eject anyway\":\"Eject anyway\",\"仍然弹出\":\"Eject anyway\",\"仍然退出\":\"Eject anyway\",\"Expulsar de todos modos\":\"Eject anyway\",\"Eject track\":\"Eject track\",\"卸载曲目\":\"Eject track\",\"卸載曲目\":\"Eject track\",\"Expulsar pista\":\"Eject track\",\"Enabled\":\"Enabled\",\"已启用\":\"Enabled\",\"已啟用\":\"Enabled\",\"Habilitado\":\"Enabled\",\"Encoder Behavior\":\"Encoder Behavior\",\"旋钮行为\":\"Encoder Behavior\",\"旋鈕行為\":\"Encoder Behavior\",\"Comportamiento del selector\":\"Encoder Behavior\",\"Engine Lighting\":\"Engine Lighting\",\"Engine 灯光\":\"Engine Lighting\",\"Engine 燈光\":\"Engine Lighting\",\"Iluminación Engine\":\"Engine Lighting\",\"Factory Reset\":\"Factory Reset\",\"恢复出厂设置\":\"Factory Reset\",\"恢復原廠設定\":\"Factory Reset\",\"Restablecer a fábrica\":\"Factory Reset\",\"Failed to load track\":\"Failed to load track\",\"曲目加载失败\":\"Failed to load track\",\"曲目載入失敗\":\"Failed to load track\",\"Error al cargar la pista\":\"Failed to load track\",\"Features\":\"Features\",\"功能\":\"Features\",\"Funciones\":\"Features\",\"Fetching more content..\":\"Fetching more content..\",\"正在加载更多内容…\":\"Fetching more content..\",\"正在載入更多內容…\":\"Fetching more content..\",\"Cargando más contenido…\":\"Fetching more content..\",\"Fetching more tracks...\":\"Fetching more tracks...\",\"正在加载更多曲目…\":\"Fetching more tracks...\",\"正在載入更多曲目…\":\"Fetching more tracks...\",\"Cargando más pistas…\":\"Fetching more tracks...\",\"Fetching...\":\"Fetching...\",\"正在加载…\":\"Loading…\",\"正在載入…\":\"Loading…\",\"Cargando…\":\"Loading..\",\"File Type\":\"File Type\",\"文件类型\":\"File Type\",\"檔案類型\":\"File Type\",\"Tipo de archivo\":\"File Type\",\"File unavailable.\":\"File unavailable.\",\"文件不可用。\":\"File unavailable.\",\"檔案無法使用。\":\"File unavailable.\",\"Archivo no disponible.\":\"File unavailable.\",\"Files\":\"Files\",\"文件\":\"Files\",\"檔案\":\"Files\",\"Archivos\":\"Files\",\"Filters\":\"Filters\",\"筛选\":\"Filters\",\"篩選\":\"Filters\",\"Filtros\":\"Filters\",\"Firmware Update Mode\":\"Firmware Update Mode\",\"固件更新模式\":\"Firmware Update Mode\",\"韌體更新模式\":\"Firmware Update Mode\",\"Modo de actualización de firmware\":\"Firmware Update Mode\",\"Folder\":\"Folder\",\"文件夹\":\"Folder\",\"資料夾\":\"Folder\",\"Carpeta\":\"Folder\",\"Force\":\"Force\",\"强制\":\"Force\",\"強制\":\"Force\",\"Forzar\":\"Force\",\"General Settings\":\"General Settings\",\"常规设置\":\"General Settings\",\"一般設定\":\"General Settings\",\"Ajustes generales\":\"General Settings\",\"Genre\":\"Genre\",\"流派\":\"Genre\",\"曲風\":\"Genre\",\"Género\":\"Genre\",\"Half BPM\":\"Half BPM\",\"BPM 减半\":\"Half BPM\",\"BPM 減半\":\"Half BPM\",\"Mitad de BPM\":\"Half BPM\",\"Headphone Gain\":\"Headphone Gain\",\"耳机增益\":\"Headphone Gain\",\"耳機增益\":\"Headphone Gain\",\"Ganancia de auriculares\":\"Headphone Gain\",\"Hide Played\":\"Hide Played\",\"隐藏已播放\":\"Hide Played\",\"隱藏已播放\":\"Hide Played\",\"Ocultar reproducidas\":\"Hide Played\",\"Hide Title/Artist\":\"Hide Title/Artist\",\"隐藏歌名/歌手\":\"Hide Title/Artist\",\"隱藏歌名/歌手\":\"Hide Title/Artist\",\"Ocultar título/artista\":\"Hide Title/Artist\",\"History\":\"History\",\"历史记录\":\"History\",\"歷史紀錄\":\"History\",\"Historial\":\"History\",\"Ignore\":\"Ignore\",\"忽略\":\"Ignore\",\"Ignorar\":\"Ignore\",\"Import\":\"Import\",\"导入\":\"Import\",\"匯入\":\"Import\",\"Importar\":\"Import\",\"Increase BPM\":\"Increase BPM\",\"提高 BPM\":\"Increase BPM\",\"Aumentar BPM\":\"Increase BPM\",\"Info\":\"Info\",\"信息\":\"Info\",\"資訊\":\"Info\",\"Join\":\"Join\",\"加入\":\"Join\",\"Conectar\":\"Join\",\"Key\":\"Key\",\"调性\":\"Key\",\"調性\":\"Key\",\"Tonalidad\":\"Key\",\"Key Adjust\":\"Key Adjust\",\"调性调整\":\"Key Adjust\",\"調性調整\":\"Key Adjust\",\"Ajuste de tonalidad\":\"Key Adjust\",\"Key Filter\":\"Key Filter\",\"调性筛选\":\"Key Filter\",\"調性篩選\":\"Key Filter\",\"Filtro de tonalidad\":\"Key Filter\",\"Key Notation\":\"Key Notation\",\"调性记法\":\"Key Notation\",\"調性記法\":\"Key Notation\",\"Notación de tonalidad\":\"Key Notation\",\"Key Sync Mode\":\"Key Sync Mode\",\"调性同步模式\":\"Key Sync Mode\",\"調性同步模式\":\"Key Sync Mode\",\"Modo Key Sync\":\"Key Sync Mode\",\"LOG IN\":\"LOG IN\",\"登录\":\"Log In\",\"登入\":\"Log In\",\"INICIAR SESIÓN\":\"LOG IN\",\"LOG OUT\":\"LOG OUT\",\"退出登录\":\"Log Out\",\"登出\":\"Log Out\",\"CERRAR SESIÓN\":\"LOG OUT\",\"Label\":\"Label\",\"厂牌\":\"Label\",\"廠牌\":\"Label\",\"Sello\":\"Label\",\"Large\":\"Large\",\"大\":\"Large\",\"Grande\":\"Large\",\"Legal\":\"Legal\",\"法律信息\":\"Legal\",\"法律資訊\":\"Legal\",\"Lighting\":\"Lighting\",\"灯光\":\"Lighting\",\"燈光\":\"Lighting\",\"Iluminación\":\"Lighting\",\"Live Stream\":\"Live Stream\",\"直播推流\":\"Live Stream\",\"Transmisión en directo\":\"Live Stream\",\"Lock Playing Deck\":\"Lock Playing Deck\",\"锁定播放中的碟机\":\"Lock Playing Deck\",\"鎖定播放中的碟機\":\"Lock Playing Deck\",\"Bloquear deck en reproducción\":\"Lock Playing Deck\",\"Log In\":\"Log In\",\"Iniciar sesión\":\"Log In\",\"Logged Out\":\"Logged Out\",\"已退出登录\":\"Logged Out\",\"已登出\":\"Logged Out\",\"Sesión cerrada\":\"Logged Out\",\"Login Failed\":\"Login Failed\",\"登录失败\":\"Login Failed\",\"登入失敗\":\"Login Failed\",\"Error de inicio de sesión\":\"Login Failed\",\"Lost Connection\":\"Lost Connection\",\"连接已断开\":\"Lost Connection\",\"連線已中斷\":\"Lost Connection\",\"Conexión perdida\":\"Lost Connection\",\"Maintain Play State on Load\":\"Maintain Play State on Load\",\"加载时保持播放状态\":\"Maintain Play State on Load\",\"載入時保持播放狀態\":\"Maintain Play State on Load\",\"Mantener estado de reproducción al cargar\":\"Maintain Play State on Load\",\"Match to Deck\":\"Match to Deck\",\"匹配到碟机\":\"Match to Deck\",\"比對到碟機\":\"Match to Deck\",\"Igualar al deck\":\"Match to Deck\",\"Mid\":\"Mid\",\"中\":\"Mid\",\"Medios\":\"Mid\",\"Mixer\":\"Mixer\",\"混音台\":\"Mixer\",\"混音器\":\"Mixer\",\"Mezclador\":\"Mixer\",\"Motorized Platter Start\":\"Motorized Platter Start\",\"电动转盘启动\":\"Motorized Platter Start\",\"電動轉盤啟動\":\"Motorized Platter Start\",\"Arranque del plato motorizado\":\"Motorized Platter Start\",\"Name\":\"Name\",\"名称\":\"Name\",\"名稱\":\"Name\",\"Nombre\":\"Name\",\"Needle Lock\":\"Needle Lock\",\"唱针锁定\":\"Needle Lock\",\"唱針鎖定\":\"Needle Lock\",\"Bloqueo de aguja\":\"Needle Lock\",\"Network\":\"Network\",\"网络\":\"Network\",\"網路\":\"Network\",\"Red\":\"Network\",\"New features available\":\"New features available\",\"有新功能可用\":\"New features available\",\"Nuevas funciones disponibles\":\"New features available\",\"No Files Found\":\"No Files Found\",\"未找到文件\":\"No Files Found\",\"找不到檔案\":\"No Files Found\",\"No se encontraron archivos\":\"No Files Found\",\"No History Lists Found\":\"No History Lists Found\",\"未找到历史列表\":\"No History Lists Found\",\"找不到歷史清單\":\"No History Lists Found\",\"No se encontraron listas de historial\":\"No History Lists Found\",\"No Playlists Found\":\"No Playlists Found\",\"未找到歌单\":\"No Playlists Found\",\"找不到歌單\":\"No Playlists Found\",\"No se encontraron listas de reproducción\":\"No Playlists Found\",\"No Search Results\":\"No Search Results\",\"无搜索结果\":\"No Search Results\",\"沒有搜尋結果\":\"No Search Results\",\"Sin resultados de búsqueda\":\"No Search Results\",\"No Tracks Found\":\"No Tracks Found\",\"未找到曲目\":\"No Tracks Found\",\"找不到曲目\":\"No Tracks Found\",\"No se encontraron pistas\":\"No Tracks Found\",\"No tracks on this folder level.\\\\nTracks may be contained in subfolders.\":\"No tracks on this folder level.\\\\nTracks may be contained in subfolders.\",\"此文件夹层级没有曲目。\\\\n曲目可能在子文件夹中。\":\"No tracks on this folder level.\\\\nTracks may be contained in subfolders.\",\"此資料夾層級沒有曲目。\\\\n曲目可能在子資料夾中。\":\"No tracks on this folder level.\\\\nTracks may be contained in subfolders.\",\"No hay pistas en este nivel de carpeta.\\\\nLas pistas pueden estar en subcarpetas.\":\"No tracks on this folder level.\\\\nTracks may be contained in subfolders.\",\"Select a year or month folder, or a history list to view history content.\":\"Select a year or month folder, or a history list to view history content.\",\"选择年份或月份文件夹，或历史记录列表，以查看历史内容。\":\"Select a year or month folder, or a history list to view history content.\",\"選擇年份或月份資料夾，或歷史紀錄清單，以查看歷史內容。\":\"Select a year or month folder, or a history list to view history content.\",\"Selecciona una carpeta de año o mes, o una lista del historial, para ver su contenido.\":\"Select a year or month folder, or a history list to view history content.\",\"No connection\":\"No connection\",\"无连接\":\"No connection\",\"沒有連線\":\"No connection\",\"Sin conexión\":\"No connection\",\"No network connection was detected.\":\"No network connection was detected.\",\"未检测到网络连接。\":\"No network connection was detected.\",\"未偵測到網路連線。\":\"No network connection was detected.\",\"No se detectó ninguna conexión de red.\":\"No network connection was detected.\",\"Not Enough Disk Space\":\"Not Enough Disk Space\",\"磁盘空间不足\":\"Not Enough Disk Space\",\"磁碟空間不足\":\"Not Enough Disk Space\",\"Espacio insuficiente en disco\":\"Not Enough Disk Space\",\"Nudge Sensitivity\":\"Nudge Sensitivity\",\"微调灵敏度\":\"Nudge Sensitivity\",\"微調靈敏度\":\"Nudge Sensitivity\",\"Sensibilidad de nudge\":\"Nudge Sensitivity\",\"Ok\":\"Ok\",\"确定\":\"OK\",\"確定\":\"OK\",\"Aceptar\":\"OK\",\"On Air Mode\":\"On Air Mode\",\"On Air 模式\":\"On Air Mode\",\"Modo On Air\":\"On Air Mode\",\"Open\":\"Open\",\"打开\":\"Open\",\"開啟\":\"Open\",\"Abrir\":\"Open\",\"Other\":\"Other\",\"其他\":\"Other\",\"Otros\":\"Other\",\"Output Equalizer\":\"Output Equalizer\",\"输出均衡器\":\"Output Equalizer\",\"輸出等化器\":\"Output Equalizer\",\"Ecualizador de salida\":\"Output Equalizer\",\"Pad Lock\":\"Pad Lock\",\"打击垫锁定\":\"Pad Lock\",\"打擊墊鎖定\":\"Pad Lock\",\"Bloqueo de pads\":\"Pad Lock\",\"Pairing Failed\":\"Pairing Failed\",\"配对失败\":\"Pairing Failed\",\"配對失敗\":\"Pairing Failed\",\"Error de emparejamiento\":\"Pairing Failed\",\"Password\":\"Password\",\"密码\":\"Password\",\"密碼\":\"Password\",\"Contraseña\":\"Password\",\"Paused\":\"Paused\",\"已暂停\":\"Paused\",\"已暫停\":\"Paused\",\"En pausa\":\"Paused\",\"Paused Hot Cue Behavior\":\"Paused Hot Cue Behavior\",\"暂停时 Hot Cue 行为\":\"Paused Hot Cue Behavior\",\"暫停時 Hot Cue 行為\":\"Paused Hot Cue Behavior\",\"Comportamiento de Hot Cue en pausa\":\"Paused Hot Cue Behavior\",\"Paused Saved Loop Behavior\":\"Paused Saved Loop Behavior\",\"暂停时 Saved Loop 行为\":\"Paused Saved Loop Behavior\",\"暫停時 Saved Loop 行為\":\"Paused Saved Loop Behavior\",\"Comportamiento de Saved Loop en pausa\":\"Paused Saved Loop Behavior\",\"Performance Pads\":\"Performance Pads\",\"演奏打击垫\":\"Performance Pads\",\"演奏打擊墊\":\"Performance Pads\",\"Pads de actuación\":\"Performance Pads\",\"Pitch Bend Behavior\":\"Pitch Bend Behavior\",\"变速微调行为\":\"Pitch Bend Behavior\",\"變速微調行為\":\"Pitch Bend Behavior\",\"Comportamiento de Pitch Bend\":\"Pitch Bend Behavior\",\"Pitch Control Type\":\"Pitch Control Type\",\"变速键功能\":\"Pitch Control Type\",\"變速鍵功能\":\"Pitch Control Type\",\"Tipo de control de pitch\":\"Pitch Control Type\",\"Pitch Range\":\"Pitch Range\",\"变速范围\":\"Range\",\"變速範圍\":\"Range\",\"Rango de pitch\":\"Pitch Range\",\"Platter Touch Sensitivity\":\"Platter Touch Sensitivity\",\"转盘触摸灵敏度\":\"Platter Touch Sensitivity\",\"轉盤觸控靈敏度\":\"Platter Touch Sensitivity\",\"Sensibilidad táctil del plato\":\"Platter Touch Sensitivity\",\"Player #\":\"Player #\",\"碟机编号 #\":\"Player #\",\"碟機編號 #\":\"Player #\",\"Reproductor #\":\"Player #\",\"Playhead Position\":\"Playhead Position\",\"播放头位置\":\"Playhead Position\",\"播放頭位置\":\"Playhead Position\",\"Posición del cabezal\":\"Playhead Position\",\"Playlists\":\"Playlists\",\"歌单\":\"Playlists\",\"歌單\":\"Playlists\",\"Listas\":\"Playlists\",\"Please check your internet connection.\":\"Please check your internet connection.\",\"请检查网络连接。\":\"Please check your internet connection.\",\"請檢查網路連線。\":\"Please check your internet connection.\",\"Comprueba tu conexión a internet.\":\"Please check your internet connection.\",\"Please wait...\":\"Please wait...\",\"请稍候…\":\"Please wait...\",\"請稍候…\":\"Please wait...\",\"Espera, por favor…\":\"Please wait...\",\"Preview Volume\":\"Preview Volume\",\"预览音量\":\"Preview Volume\",\"預覽音量\":\"Preview Volume\",\"Volumen de preescucha\":\"Preview Volume\",\"Quantize\":\"Quantize\",\"量化\":\"Quantize\",\"Cuantización\":\"Quantize\",\"RESET\":\"RESET\",\"重置\":\"Reset\",\"重設\":\"Reset\",\"RESTABLECER\":\"RESET\",\"Read-only\":\"Read-only\",\"只读\":\"Read-only\",\"唯讀\":\"Read-only\",\"Solo lectura\":\"Read-only\",\"Reboot\":\"Reboot\",\"重启\":\"Restart\",\"重新開機\":\"Reboot\",\"Reiniciar\":\"Restart\",\"Record\":\"Record\",\"录音\":\"Recording\",\"錄音\":\"Recording\",\"Grabar\":\"Record\",\"Recording\":\"Recording\",\"Grabación\":\"Recording\",\"Recording Gain\":\"Recording Gain\",\"录音增益\":\"Recording Gain\",\"錄音增益\":\"Recording Gain\",\"Ganancia de grabación\":\"Recording Gain\",\"Reload\":\"Reload\",\"重新加载\":\"Reload\",\"重新載入\":\"Reload\",\"Recargar\":\"Reload\",\"Remind Later\":\"Remind Later\",\"稍后提醒\":\"Remind Later\",\"稍後提醒\":\"Remind Later\",\"Recordar más tarde\":\"Remind Later\",\"Reset\":\"Reset\",\"Restablecer\":\"Reset\",\"Reset Current View\":\"Reset Current View\",\"重置当前视图\":\"Reset Current View\",\"重設目前視圖\":\"Reset Current View\",\"Restablecer vista actual\":\"Reset Current View\",\"Save View\":\"Save View\",\"保存视图\":\"Save View\",\"儲存視圖\":\"Save View\",\"Guardar vista\":\"Save View\",\"Reset Played Tracks\":\"Reset Played Tracks\",\"重置已播放曲目\":\"Reset Played Tracks\",\"重設已播放曲目\":\"Reset Played Tracks\",\"Restablecer pistas reproducidas\":\"Reset Played Tracks\",\"Reset to Defaults\":\"Reset to Defaults\",\"恢复默认\":\"Default\",\"恢復預設\":\"Default\",\"Restablecer predeterminados\":\"Reset to Defaults\",\"Restart\":\"Restart\",\"重新啟動\":\"Restart\",\"RGB Waveform Creation\":\"RGB Waveform Creation\",\"生成 RGB 波形\":\"RGB Waveform Creation\",\"產生 RGB 波形\":\"RGB Waveform Creation\",\"Creación de forma de onda RGB\":\"RGB Waveform Creation\",\"RGB Waveforms and Track Overviews will be built when loading to deck.\":\"RGB Waveforms and Track Overviews will be built when loading to deck.\",\"RGB 波形和曲目概览会在加载到碟机时生成。\":\"RGB Waveforms and Track Overviews will be built when loading to deck.\",\"RGB 波形和曲目概覽會在載入碟機時產生。\":\"RGB Waveforms and Track Overviews will be built when loading to deck.\",\"Las formas de onda RGB y resúmenes de pista se generarán al cargar en el deck.\":\"RGB Waveforms and Track Overviews will be built when loading to deck.\",\"SELECT\":\"SELECT\",\"选择\":\"Select\",\"選擇\":\"Select\",\"SELECCIONAR\":\"SELECT\",\"Sampler Output\":\"Sampler Output\",\"采样器输出\":\"Sampler Output\",\"取樣器輸出\":\"Sampler Output\",\"Salida del sampler\":\"Sampler Output\",\"Sampler Volume\":\"Sampler Volume\",\"采样器音量\":\"Sampler Volume\",\"取樣器音量\":\"Sampler Volume\",\"Volumen del sampler\":\"Sampler Volume\",\"Saved Loop Behavior\":\"Saved Loop Behavior\",\"Saved Loop 行为\":\"Saved Loop Behavior\",\"Saved Loop 行為\":\"Saved Loop Behavior\",\"Comportamiento de Saved Loop\":\"Saved Loop Behavior\",\"Screen Saver Time\":\"Screen Saver Time\",\"屏保时间\":\"Screen Saver Time\",\"螢幕保護時間\":\"Screen Saver Time\",\"Tiempo del salvapantallas\":\"Screen Saver Time\",\"Search\":\"Search\",\"搜索\":\"SEARCH\",\"搜尋\":\"SEARCH\",\"Buscar\":\"Search\",\"Search All\":\"Search All\",\"搜索全部\":\"Search All\",\"搜尋全部\":\"Search All\",\"Buscar todo\":\"Search All\",\"Security\":\"Security\",\"安全\":\"Safety\",\"安全性\":\"Security\",\"Seguridad\":\"Security\",\"Select\":\"Select\",\"Seleccionar\":\"Select\",\"Select Wi-Fi network\":\"Select Wi-Fi network\",\"选择 Wi-Fi 网络\":\"Select Wi-Fi network\",\"選擇 Wi-Fi 網路\":\"Select Wi-Fi network\",\"Seleccionar red Wi-Fi\":\"Select Wi-Fi network\",\"Select storage device\":\"Select storage device\",\"选择存储设备\":\"Select storage device\",\"選擇儲存裝置\":\"Select storage device\",\"Seleccionar dispositivo de almacenamiento\":\"Select storage device\",\"Select your Time Zone\":\"Select your Time Zone\",\"选择时区\":\"Select your Time Zone\",\"選擇時區\":\"Select your Time Zone\",\"Selecciona tu zona horaria\":\"Select your Time Zone\",\"Services\":\"Services\",\"服务\":\"Services\",\"服務\":\"Services\",\"Servicios\":\"Services\",\"Set Time Zone Manually\":\"Set Time Zone Manually\",\"手动设置时区\":\"Set Time Zone Manually\",\"手動設定時區\":\"Set Time Zone Manually\",\"Ajustar zona horaria manualmente\":\"Set Time Zone Manually\",\"Smart Scratch\":\"Smart Scratch\",\"智能搓碟\":\"Smart Scratch\",\"智慧刷碟\":\"Smart Scratch\",\"Smart Sync\":\"Smart Sync\",\"智能同步\":\"Smart Sync\",\"智慧同步\":\"Smart Sync\",\"Source\":\"Source\",\"来源\":\"Source\",\"來源\":\"Source\",\"Fuente\":\"Source\",\"Standard\":\"Standard\",\"标准\":\"Normal\",\"標準\":\"Normal\",\"Estándar\":\"Standard\",\"Start\":\"Start\",\"开始\":\"Start\",\"開始\":\"Start\",\"Iniciar\":\"Start\",\"Statistics\":\"Statistics\",\"统计\":\"Statistics\",\"統計\":\"Statistics\",\"Estadísticas\":\"Statistics\",\"Status\":\"Status\",\"状态\":\"Status\",\"狀態\":\"Status\",\"Estado\":\"Status\",\"Streaming\":\"Streaming\",\"流媒体\":\"Streaming\",\"串流\":\"Streaming\",\"Sync\":\"Sync\",\"同步\":\"Sync\",\"Sync Button Action\":\"Sync Button Action\",\"Sync 按钮动作\":\"Sync Button Action\",\"Sync 按鈕動作\":\"Sync Button Action\",\"Acción del botón Sync\":\"Sync Button Action\",\"Sync Indicator\":\"Sync Indicator\",\"同步指示\":\"Sync Indicator\",\"Indicador de sincronización\":\"Sync Indicator\",\"Sync Mode\":\"Sync Mode\",\"同步模式\":\"Sync Mode\",\"Modo de sincronización\":\"Sync Mode\",\"Sync Time\":\"Sync Time\",\"同步时间\":\"Sync Time\",\"同步時間\":\"Sync Time\",\"Sincronizar hora\":\"Sync Time\",\"System Date\":\"System Date\",\"系统日期\":\"System Date\",\"系統日期\":\"System Date\",\"Fecha del sistema\":\"System Date\",\"Time Format\":\"Time Format\",\"时间格式\":\"Time Format\",\"時間格式\":\"Time Format\",\"Formato de hora\":\"Time Format\",\"Time Zone\":\"Time Zone\",\"时区\":\"Time Zone\",\"時區\":\"Time Zone\",\"Zona horaria\":\"Time Zone\",\"Time/Date\":\"Time/Date\",\"时间/日期\":\"Time/Date\",\"時間/日期\":\"Time/Date\",\"Hora/Fecha\":\"Time/Date\",\"Touch deck to load playlist\":\"Touch deck to load playlist\",\"触摸碟机以加载歌单\":\"Touch deck to load playlist\",\"觸控碟機以載入歌單\":\"Touch deck to load playlist\",\"Toca el deck para cargar la lista de reproducción\":\"Touch deck to load playlist\",\"Track Download Failed\":\"Track Download Failed\",\"曲目下载失败\":\"Track Download Failed\",\"曲目下載失敗\":\"Track Download Failed\",\"Error al descargar la pista\":\"Track Download Failed\",\"Track End Warning\":\"Track End Warning\",\"曲目结束提醒\":\"Track End Warning\",\"曲目結束提醒\":\"Track End Warning\",\"Aviso de fin de pista\":\"Track End Warning\",\"Track Not Available\":\"Track Not Available\",\"曲目不可用\":\"Track Not Available\",\"曲目無法使用\":\"Track Not Available\",\"Pista no disponible\":\"Track Not Available\",\"Track Preview\":\"Track Preview\",\"曲目预览\":\"Track Preview\",\"曲目預覽\":\"Track Preview\",\"Preescucha de pista\":\"Track Preview\",\"Track Speed\":\"Track Speed\",\"曲目速度\":\"Track Speed\",\"Velocidad de pista\":\"Track Speed\",\"Track Start Position\":\"Track Start Position\",\"曲目起始位置\":\"Track Start Position\",\"Posición de inicio de pista\":\"Track Start Position\",\"Track Title\":\"Track Title\",\"曲目标题\":\"Track Title\",\"曲目標題\":\"Track Title\",\"Título de pista\":\"Track Title\",\"Tracklist Waveform\":\"Tracklist Waveform\",\"曲目列表波形\":\"Tracklist Waveform\",\"Forma de onda en lista de pistas\":\"Tracklist Waveform\",\"Tracks\":\"Tracks\",\"曲目\":\"Tracks\",\"Pistas\":\"Tracks\",\"Treble\":\"Treble\",\"高音\":\"Treble\",\"Agudos\":\"Treble\",\"UI Scale\":\"UI Scale\",\"界面缩放\":\"UI Scale\",\"介面縮放\":\"UI Scale\",\"Escala de interfaz\":\"UI Scale\",\"Turntable Mode\":\"Turntable Mode\",\"唱盘模式\":\"Turntable Mode\",\"唱盤模式\":\"Turntable Mode\",\"Modo tocadiscos\":\"Turntable Mode\",\"Update\":\"Update\",\"更新\":\"Update\",\"Actualizar\":\"Update\",\"Update FW\":\"Update FW\",\"更新固件\":\"Update Firmware\",\"更新韌體\":\"Update Firmware\",\"Actualizar firmware\":\"Update Firmware\",\"Update Firmware\":\"Update Firmware\",\"Update Now\":\"Update Now\",\"立即更新\":\"Update Now\",\"Actualizar ahora\":\"Update Now\",\"Now\":\"Now\",\"立即\":\"Instant\",\"Ahora\":\"Now\",\"Username\":\"Username\",\"用户名\":\"Username\",\"使用者名稱\":\"Username\",\"Nombre de usuario\":\"Username\",\"VU Meter Mode\":\"VU Meter Mode\",\"VU 表模式\":\"VU Meter Mode\",\"Modo vúmetro\":\"VU Meter Mode\",\"Waveform Orientation\":\"Waveform Orientation\",\"波形方向\":\"Waveform Orientation\",\"Orientación de forma de onda\":\"Waveform Orientation\",\"Waveform Style\":\"Waveform Style\",\"波形样式\":\"Waveform Style\",\"波形樣式\":\"Waveform Style\",\"Estilo de forma de onda\":\"Waveform Style\",\"Waveforms\":\"Waveforms\",\"波形\":\"Waveforms\",\"Formas de onda\":\"Waveforms\",\"Wi-Fi Login Error\":\"Wi-Fi Login Error\",\"Wi-Fi 登录错误\":\"Wi-Fi Login Error\",\"Wi-Fi 登入錯誤\":\"Wi-Fi Login Error\",\"Error de inicio de sesión Wi-Fi\":\"Wi-Fi Login Error\",\"You're running the latest version\":\"You're running the latest version\",\"已是最新版本\":\"You're running the latest version\",\"Tienes la versión más reciente\":\"You're running the latest version\",\"Language\":\"Language\",\"语言\":\"Language\",\"語言\":\"Language\",\"Idioma\":\"Language\",\"My Playlists\":\"My Playlists\",\"我的歌单\":\"My Playlists\",\"我的歌單\":\"My Playlists\",\"Mis listas de reproducción\":\"My Playlists\",\"My Collection\":\"My Collection\",\"我的收藏\":\"My Collection\",\"Mi colección\":\"My Collection\",\"On\":\"On\",\"开\":\"On\",\"開\":\"On\",\"Activado\":\"On\",\"Off\":\"Off\",\"关\":\"Off\",\"關\":\"Off\",\"Desactivado\":\"Off\",\"Yes\":\"Yes\",\"是\":\"Yes\",\"Sí\":\"Yes\",\"No\":\"No\",\"否\":\"No\",\"Light\":\"Light\",\"浅色\":\"Light\",\"淺色\":\"Light\",\"Claro\":\"Light\",\"Dark\":\"Dark\",\"深色\":\"Dark\",\"Oscuro\":\"Dark\",\"Control Center\":\"Control Center\",\"控制中心\":\"Control Center\",\"Centro de control\":\"Control Center\",\"Layout\":\"Layout\",\"布局\":\"Layout\",\"版面\":\"Layout\",\"Disposición\":\"Layout\",\"Profile\":\"Profile\",\"配置\":\"Profile\",\"設定檔\":\"Profile\",\"Perfil\":\"Profile\",\"Settings\":\"Settings\",\"设置\":\"Settings\",\"設定\":\"Settings\",\"Ajustes\":\"Settings\",\"Display\":\"Display\",\"显示\":\"Display\",\"顯示\":\"Display\",\"Pantalla\":\"Display\",\"Library\":\"Library\",\"Biblioteca\":\"Library\",\"Playback\":\"Playback\",\"播放\":\"Playback\",\"Reproducción\":\"Playback\",\"Safety\":\"Safety\",\"Protección\":\"Safety\",\"Performance\":\"Performance\",\"演奏\":\"Performance\",\"Actuación\":\"Performance\",\"Cues/Loops\":\"Cues/Loops\",\"Cue / Loop\":\"Cues/Loops\",\"Cues / Loops\":\"Cues/Loops\",\"Deck Colors\":\"Deck Colors\",\"碟机颜色\":\"Deck Colors\",\"碟機顏色\":\"Deck Colors\",\"Colores de deck\":\"Deck Colors\",\"Theme\":\"Theme\",\"主题\":\"Theme\",\"主題\":\"Theme\",\"Tema\":\"Theme\",\"Advanced\":\"Advanced\",\"高级\":\"Advanced\",\"進階\":\"Advanced\",\"Avanzado\":\"Advanced\",\"Fx\":\"Fx\",\"效果\":\"Fx\",\"FX\":\"Fx\",\"Couldn't load the login code. Tap the code to retry.\":\"Couldn't load the login code. Tap the code to retry.\",\"没能获取登录二维码，点一下二维码重试。\":\"Couldn't load the login code. Tap the code to retry.\",\"沒能取得登入 QR Code，點一下 QR Code 重試。\":\"Couldn't load the login code. Tap the code to retry.\",\"No se pudo cargar el código de inicio de sesión. Toca el código para reintentar.\":\"Couldn't load the login code. Tap the code to retry.\",\"Confirm on your phone\":\"Confirm on your phone\",\"请在手机上确认\":\"Confirm on your phone\",\"請在手機上確認\":\"Confirm on your phone\",\"Confirma en tu teléfono\":\"Confirm on your phone\",\"Scan in the NetEase Cloud Music app, not with the camera or WeChat\":\"Scan in the NetEase Cloud Music app, not with the camera or WeChat\",\"用网易云音乐 App 的「扫一扫」扫码，不要用相机或微信\":\"Scan in the NetEase Cloud Music app, not with the camera or WeChat\",\"用網易雲音樂 App 的「掃一掃」掃碼，不要用相機或微信\":\"Scan in the NetEase Cloud Music app, not with the camera or WeChat\",\"Escanea desde la app de NetEase Cloud Music, no con la cámara o WeChat\":\"Scan in the NetEase Cloud Music app, not with the camera or WeChat\",\"Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.\":\"Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.\",\"只有一部手机？先用相机拍下这个二维码，再在 App 的「扫一扫」里点「相册」选这张照片。\":\"Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.\",\"只有一部手機？先用相機拍下這個 QR 碼，再在 App 的「掃一掃」裡點「相簿」選這張照片。\":\"Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.\",\"¿Solo un teléfono? Toma una foto a este código, luego en la app toca Escanear y elige la foto del Álbum.\":\"Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.\",\"Scan with your phone camera. Phone and deck must be on the same network.\":\"Scan with your phone camera. Phone and deck must be on the same network.\",\"请用手机相机扫码。手机和碟机要连同一个 Wi-Fi。\":\"Scan with your phone camera. Phone and deck must be on the same network.\",\"請用手機相機掃碼。手機和碟機要連同一個 Wi-Fi。\":\"Scan with your phone camera. Phone and deck must be on the same network.\",\"Escanea con la cámara de tu teléfono. El teléfono y el deck deben estar en la misma red.\":\"Scan with your phone camera. Phone and deck must be on the same network.\",\"Not now\":\"Not now\",\"暂不登录\":\"Not now\",\"暫不登入\":\"Not now\",\"Ahora no\":\"Not now\",\"Switch account\":\"Switch account\",\"切换账号\":\"Switch account\",\"切換帳號\":\"Switch account\",\"Cambiar de cuenta\":\"Switch account\",\"Scan to log in\":\"Scan to log in\",\"扫码登录\":\"Scan to log in\",\"掃碼登入\":\"Scan to log in\",\"Entrar con QR\":\"Scan to log in\",\"Connecting to\":\"Connecting to\",\"正在连接\":\"Connecting to\",\"正在連接\":\"Connecting to\",\"Conectando a\":\"Connecting to\",\"Waiting for confirmation\":\"Waiting for confirmation\",\"等待确认\":\"Waiting for confirmation\",\"等待確認\":\"Waiting for confirmation\",\"Esperando confirmación\":\"Waiting for confirmation\",\"WAITING FOR\":\"WAITING FOR\",\"正在等待\":\"WAITING FOR\",\"ESPERANDO A\":\"WAITING FOR\",\"NetEase Cloud Music\":\"NetEase Cloud Music\",\"网易云音乐\":\"NetEase Cloud Music\",\"網易雲音樂\":\"NetEase Cloud Music\",\"Streaming Quality\":\"Streaming Quality\",\"流媒体音质\":\"Streaming Quality\",\"串流音質\":\"Streaming Quality\",\"Calidad de streaming\":\"Streaming Quality\",\"NetEase Download\":\"NetEase Download\",\"网易云下载方式\":\"NetEase Download\",\"網易雲下載方式\":\"NetEase Download\",\"Descarga de NetEase\":\"NetEase Download\",\"Official\":\"Official\",\"官方直下\":\"Official\",\"Oficial\":\"Official\",\"Deemix First\":\"Deemix First\",\"Deemix 优先\":\"Deemix First\",\"Deemix 優先\":\"Deemix First\",\"Deemix primero\":\"Deemix First\",\"Scan with your phone camera.\":\"Scan with your phone camera.\",\"用手机相机扫码\":\"Scan with your phone camera.\",\"用手機相機掃碼\":\"Scan with your phone camera.\",\"Escanea con la cámara de tu teléfono.\":\"Scan with your phone camera.\",\"Low\":\"Low\",\"低\":\"Low\",\"Baja\":\"Low\",\"High\":\"High\",\"高\":\"High\",\"Alta\":\"High\",\"Max\":\"Max\",\"最高\":\"Max\",\"Máxima\":\"Max\",\"OmniSource (Drives in Streaming)\":\"OmniSource (Drives in Streaming)\",\"OmniSource（在流媒体中显示 U 盘/SD）\":\"OmniSource (Drives in Streaming)\",\"OmniSource（在串流中顯示 USB/SD）\":\"OmniSource (Drives in Streaming)\",\"OmniSource (unidades en streaming)\":\"OmniSource (Drives in Streaming)\",\"Master Soft Clipper\":\"Master Soft Clipper\",\"0dB 防破音软限幅\":\"Master Soft Clipper\",\"0dB 防破音軟限幅\":\"Master Soft Clipper\",\"Soft Clipper master\":\"Master Soft Clipper\",\"Auto-Gain\":\"Auto-Gain\",\"自动增益\":\"Auto-Gain\",\"自動增益\":\"Auto-Gain\",\"Ganancia automática\":\"Auto-Gain\",\"Hi-Fi Output\":\"Hi-Fi Output\",\"Hi-Fi 高频补偿输出\":\"Hi-Fi Output\",\"Hi-Fi 高頻補償輸出\":\"Hi-Fi Output\",\"Salida Hi-Fi\":\"Hi-Fi Output\",\"Pro DJ Link\":\"Pro DJ Link\",\"Remote Load (LAN API)\":\"Remote Load (LAN API)\",\"远程加载（局域网 API）\":\"Remote Load (LAN API)\",\"遠端載入（區域網路 API）\":\"Remote Load (LAN API)\",\"Carga remota (API LAN)\":\"Remote Load (LAN API)\",\"Lossless\":\"Lossless\",\"无损\":\"Lossless\",\"無損\":\"Lossless\",\"Sin pérdidas\":\"Lossless\",\"Stems\":\"Stems\",\"分轨 Stems\":\"Stem\",\"分軌 Stems\":\"Stem\",\"Checking GitHub…\":\"Checking GitHub…\",\"正在检查 GitHub…\":\"Checking GitHub…\",\"正在檢查 GitHub…\":\"Checking GitHub…\",\"Comprobando GitHub…\":\"Checking GitHub…\",\"Updating…\":\"Updating…\",\"正在更新…\":\"Updating…\",\"Actualizando…\":\"Updating…\",\"GitHub unreachable\":\"GitHub unreachable\",\"无法连接 GitHub\":\"GitHub unreachable\",\"無法連線 GitHub\":\"GitHub unreachable\",\"No se puede conectar con GitHub\":\"GitHub unreachable\",\"New release available:\":\"New release available:\",\"有新版本：\":\"New release available:\",\"Nueva versión disponible:\":\"New release available:\",\"Up to date\":\"Up to date\",\"已是最新\":\"Up to date\",\"Actualizado\":\"Up to date\",\"no release found (no releases yet, or the repository is private)\":\"no release found (no releases yet, or the repository is private)\",\"未找到发布版本（仓库还没有发布，或是私有仓库）\":\"no release found (no releases yet, or the repository is private)\",\"未找到發佈版本（倉庫尚無發佈，或為私有倉庫）\":\"no release found (no releases yet, or the repository is private)\",\"no se encontró ninguna versión (aún no hay versiones o el repositorio es privado)\":\"no release found (no releases yet, or the repository is private)\",\"Update Failed\":\"Update Failed\",\"更新失败\":\"Update Failed\",\"更新失敗\":\"Update Failed\",\"Error al actualizar\":\"Update Failed\",\"update download failed\":\"update download failed\",\"更新下载失败\":\"update download failed\",\"更新下載失敗\":\"update download failed\",\"error al descargar la actualización\":\"update download failed\",\"update download too large\":\"update download too large\",\"更新文件过大\":\"update download too large\",\"更新檔案過大\":\"update download too large\",\"archivo de actualización demasiado grande\":\"update download too large\",\"update refused: this release is not signed\":\"update refused: this release is not signed\",\"已拒绝更新：此版本没有签名\":\"update refused: this release is not signed\",\"已拒絕更新：此版本沒有簽章\":\"update refused: this release is not signed\",\"actualización rechazada: esta versión no está firmada\":\"update refused: this release is not signed\",\"update refused: the release signature is not valid\":\"update refused: the release signature is not valid\",\"已拒绝更新：版本签名无效\":\"update refused: the release signature is not valid\",\"已拒絕更新：版本簽章無效\":\"update refused: the release signature is not valid\",\"actualización rechazada: la firma de la versión no es válida\":\"update refused: the release signature is not valid\",\"update refused: this build has no trusted release key\":\"update refused: this build has no trusted release key\",\"已拒绝更新：此固件没有内置可信发布密钥\":\"update refused: this build has no trusted release key\",\"已拒絕更新：此韌體沒有內建可信發佈金鑰\":\"update refused: this build has no trusted release key\",\"actualización rechazada: esta compilación no tiene clave de lanzamiento de confianza\":\"update refused: this build has no trusted release key\",\"update refused: the file is not in the signed checksum list\":\"update refused: the file is not in the signed checksum list\",\"已拒绝更新：文件不在已签名的校验清单中\":\"update refused: the file is not in the signed checksum list\",\"已拒絕更新：檔案不在已簽章的校驗清單中\":\"update refused: the file is not in the signed checksum list\",\"actualización rechazada: el archivo no está en la lista de sumas de verificación firmada\":\"update refused: the file is not in the signed checksum list\",\"update refused: the file does not match the signed checksum\":\"update refused: the file does not match the signed checksum\",\"已拒绝更新：文件与已签名的校验值不符\":\"update refused: the file does not match the signed checksum\",\"已拒絕更新：檔案與已簽章的校驗值不符\":\"update refused: the file does not match the signed checksum\",\"actualización rechazada: el archivo no coincide con la suma de verificación firmada\":\"update refused: the file does not match the signed checksum\",\"update refused: this release is not newer than the installed one\":\"update refused: this release is not newer than the installed one\",\"已拒绝更新：此版本不比已安装的版本新\":\"update refused: this release is not newer than the installed one\",\"已拒絕更新：此版本不比已安裝的版本新\":\"update refused: this release is not newer than the installed one\",\"actualización rechazada: esta versión no es más reciente que la instalada\":\"update refused: this release is not newer than the installed one\",\"update refused: the signature is for a different release\":\"update refused: the signature is for a different release\",\"已拒绝更新：签名属于另一个发布版本\":\"update refused: the signature is for a different release\",\"已拒絕更新：簽章屬於另一個發佈版本\":\"update refused: the signature is for a different release\",\"actualización rechazada: la firma corresponde a otra versión\":\"update refused: the signature is for a different release\",\"update refused: not enough free space on the deck\":\"update refused: not enough free space on the deck\",\"已拒绝更新：碟机剩余空间不足\":\"update refused: not enough free space on the deck\",\"已拒絕更新：碟機剩餘空間不足\":\"update refused: not enough free space on the deck\",\"actualización rechazada: no hay suficiente espacio libre en el deck\":\"update refused: not enough free space on the deck\",\"Send Anonymous Usage Statistics\":\"Send Anonymous Usage Statistics\",\"发送匿名使用统计\":\"Send Anonymous Usage Statistics\",\"傳送匿名使用統計\":\"Send Anonymous Usage Statistics\",\"Enviar estadísticas de uso anónimas\":\"Send Anonymous Usage Statistics\",\"Debug Information\":\"Debug Information\",\"调试信息\":\"Debug Information\",\"除錯資訊\":\"Debug Information\",\"Información de depuración\":\"Debug Information\",\"Save to Source\":\"Save to Source\",\"保存到来源\":\"Save to Source\",\"儲存到來源\":\"Save to Source\",\"Guardar en fuente\":\"Save to Source\",\"Other Available Updates\":\"Other Available Updates\",\"其他可用更新\":\"Other Available Updates\",\"Otras actualizaciones disponibles\":\"Other Available Updates\",\"No updates available\":\"No updates available\",\"没有可用更新\":\"No Update Available\",\"沒有可用更新\":\"No Update Available\",\"No hay actualizaciones disponibles\":\"No updates available\",\"Screen Brightness\":\"Screen Brightness\",\"屏幕亮度\":\"Screen Brightness\",\"螢幕亮度\":\"Screen Brightness\",\"Brillo de pantalla\":\"Screen Brightness\",\"Screen (Plugged In)\":\"Screen (Plugged In)\",\"屏幕（接通电源）\":\"Screen (Plugged In)\",\"螢幕（接上電源）\":\"Screen (Plugged In)\",\"Pantalla (Conectado a la corriente)\":\"Screen (Plugged In)\",\"Screen (Battery)\":\"Screen (Battery)\",\"屏幕（电池）\":\"Screen (Battery)\",\"螢幕（電池）\":\"Screen (Battery)\",\"Pantalla (Batería)\":\"Screen (Battery)\",\"Checking...\":\"Checking...\",\"正在检查…\":\"Checking...\",\"正在檢查…\":\"Checking...\",\"Comprobando…\":\"Checking...\",\"Options\":\"Options\",\"选项\":\"Options\",\"選項\":\"Options\",\"Opciones\":\"Options\",\"This will wipe all user settings and passwords from this device and restore it to its factory default configuration. The device will reboot during this process.\":\"This will wipe all user settings and passwords from this device and restore it to its factory default configuration. The device will reboot during this process.\",\"这将清除本设备上的所有用户设置和密码，并恢复出厂默认配置。设备会在此过程中重启。\":\"This will wipe all user settings and passwords from this device and restore it to its factory default configuration. The device will reboot during this process.\",\"這將清除本裝置上的所有使用者設定與密碼，並恢復原廠預設設定。裝置會在此過程中重新啟動。\":\"This will wipe all user settings and passwords from this device and restore it to its factory default configuration. The device will reboot during this process.\",\"Esto borrará todos los ajustes de usuario y contraseñas de este dispositivo y lo restaurará a su configuración predeterminada de fábrica. El dispositivo se reiniciará durante este proceso.\":\"This will wipe all user settings and passwords from this device and restore it to its factory default configuration. The device will reboot during this process.\",\"Version: ${version}\":\"Version: ${version}\",\"版本：${version}\":\"Version: ${version}\",\"Versión: ${version}\":\"Version: ${version}\",\"Prepare\":\"Prepare\",\"准备\":\"Prepare\",\"準備\":\"Prepare\",\"Preparar\":\"Prepare\",\"The QR code expired.\":\"The QR code expired.\",\"二维码已过期。\":\"The QR code expired.\",\"QR Code 已過期。\":\"The QR code expired.\",\"El código QR ha caducado.\":\"The QR code expired.\",\"Tap for a new QR code\":\"Tap for a new QR code\",\"点这里换一个新二维码\":\"Tap for a new QR code\",\"點這裡換一個新 QR Code\":\"Tap for a new QR code\",\"Toca para obtener un nuevo código QR\":\"Tap for a new QR code\",\"4-Deck Role\":\"4-Deck Role\",\"四轨角色\":\"4-Deck Role\",\"四軌角色\":\"4-Deck Role\",\"Rol de 4 decks\":\"4-Deck Role\",\"Auto\":\"Auto\",\"自动\":\"Auto\",\"自動\":\"Auto\",\"Automático\":\"Auto\",\"Turn Off\":\"Turn Off\",\"关机\":\"Turn Off\",\"關機\":\"Turn Off\",\"Apagar\":\"Turn Off\",\"Power\":\"Power\",\"电源\":\"Power\",\"電源\":\"Power\",\"Energía\":\"Power\",\"Censor Button Behavior\":\"Censor Button Behavior\",\"Censor 键行为\":\"Censor Button Behavior\",\"Censor 鍵行為\":\"Censor Button Behavior\",\"Comportamiento del botón Censor\":\"Censor Button Behavior\",\"Silent Cue\":\"Silent Cue\",\"静音 Cue\":\"Silent Cue\",\"靜音 Cue\":\"Silent Cue\",\"Waveform Zoom\":\"Waveform Zoom\",\"波形缩放\":\"Waveform Zoom\",\"波形縮放\":\"Waveform Zoom\",\"Zoom de onda\":\"Waveform Zoom\",\"Open Library\":\"Open Library\",\"打开曲库\":\"Open Library\",\"開啟曲庫\":\"Open Library\",\"Abrir biblioteca\":\"Open Library\",\"Master Limiter\":\"Master Limiter\",\"原厂主输出限幅 (dB)\":\"Master Limiter\",\"原廠主輸出限幅 (dB)\":\"Master Limiter\",\"Limitador master\":\"Master Limiter\",\"Web Console\":\"Web Console\",\"网页控制台\":\"Web Console\",\"網頁控制台\":\"Web Console\",\"Consola web\":\"Web Console\",\"Access Code\":\"Access Code\",\"访问码\":\"Access Code\",\"存取碼\":\"Access Code\",\"Código de acceso\":\"Access Code\",\"Trigger Source\":\"Trigger Source\",\"触发来源\":\"Trigger Source\",\"觸發來源\":\"Trigger Source\",\"Fuente de disparo\":\"Trigger Source\",\"Fader Echo\":\"Fader Echo\",\"推子回音\":\"Fader Echo\",\"推桿回音\":\"Fader Echo\",\"Fader Echo: Up\":\"Fader Echo: Up\",\"推子回音：仅竖推\":\"Fader Echo: Up\",\"推桿回音：僅豎推\":\"Fader Echo: Up\",\"Fader Echo: subir\":\"Fader Echo: Up\",\"Fader Echo: All\":\"Fader Echo: All\",\"推子回音：全部\":\"Fader Echo: All\",\"推桿回音：全部\":\"Fader Echo: All\",\"Fader Echo: todos\":\"Fader Echo: All\",\"All Faders\":\"All Faders\",\"全部推子\":\"All Faders\",\"全部推桿\":\"All Faders\",\"Todos\":\"All\",\"Upfader Only\":\"Upfader Only\",\"仅竖推\":\"Upfader Only\",\"僅豎推\":\"Upfader Only\",\"Solo upfader\":\"Upfader Only\",\"Upfader\":\"Upfader\",\"竖推\":\"Upfader\",\"豎推\":\"Upfader\",\"All\":\"All\",\"全部\":\"All\",\"Pad LED Brightness\":\"Pad LED Brightness\",\"打击垫亮度\":\"Pad LED Brightness\",\"打擊墊亮度\":\"Pad LED Brightness\",\"Brillo LED de pads\":\"Pad LED Brightness\",\"Dual-Column Browser\":\"Dual-Column Browser\",\"双栏浏览\":\"Dual-Column Browser\",\"雙欄瀏覽\":\"Dual-Column Browser\",\"Navegador de dos columnas\":\"Dual-Column Browser\",\"Beat Jump Pad Bank\":\"Beat Jump Pad Bank\",\"节拍跳跃打击垫\":\"Beat Jump Pad Bank\",\"節拍跳躍打擊墊\":\"Beat Jump Pad Bank\",\"Banco de pads Beat Jump\":\"Beat Jump Pad Bank\",\"Swap Loop / Beat Jump\":\"Swap Loop / Beat Jump\",\"互换循环 / 节拍跳跃\":\"Swap Loop / Beat Jump\",\"互換循環 / 節拍跳躍\":\"Swap Loop / Beat Jump\",\"Intercambiar Loop / Beat Jump\":\"Swap Loop / Beat Jump\",\"Reverse Jog Wheel\":\"Reverse Jog Wheel\",\"反转转盘方向\":\"Reverse Jog Wheel\",\"反轉轉盤方向\":\"Reverse Jog Wheel\",\"Invertir rueda jog\":\"Reverse Jog Wheel\",\"Reverse Left Jog Wheel\":\"Reverse Left Jog Wheel\",\"反转左侧转盘方向\":\"Reverse Left Jog Wheel\",\"反轉左側轉盤方向\":\"Reverse Left Jog Wheel\",\"Invertir rueda jog izquierda\":\"Reverse Left Jog Wheel\",\"Reverse Right Jog Wheel\":\"Reverse Right Jog Wheel\",\"反转右侧转盘方向\":\"Reverse Right Jog Wheel\",\"反轉右側轉盤方向\":\"Reverse Right Jog Wheel\",\"Invertir rueda jog derecha\":\"Reverse Right Jog Wheel\",\"Sync Guard Tolerance\":\"Sync Guard Tolerance\",\"同步保护容差\":\"Sync Guard Tolerance\",\"同步保護容差\":\"Sync Guard Tolerance\",\"Tolerancia de Sync Guard\":\"Sync Guard Tolerance\",\"Restore BPM on Sync Off\":\"Restore BPM on Sync Off\",\"关闭 Sync 时恢复原 BPM\":\"Restore BPM on Sync Off\",\"關閉 Sync 時還原原 BPM\":\"Restore BPM on Sync Off\",\"Restaurar BPM al apagar Sync\":\"Restore BPM on Sync Off\",\"Stems EQ\":\"Stems EQ\",\"分轨 EQ\":\"Stems EQ\",\"分軌 EQ\":\"Stems EQ\",\"Stems EQ Mode\":\"Stems EQ Mode\",\"分轨 EQ 模式\":\"Stems EQ Mode\",\"分軌 EQ 模式\":\"Stems EQ Mode\",\"Modo Stems EQ\":\"Stems EQ Mode\",\"Color FX Style\":\"Color FX Style\",\"先锋风格效果 (Color FX)\":\"Color FX Style\",\"先鋒風格效果 (Color FX)\":\"Color FX Style\",\"Estilo Color FX\":\"Color FX Style\",\"Spiral\":\"Spiral\",\"Pitch Echo\":\"Pitch Echo\",\"Slip Roll\":\"Slip Roll\",\"Dub Echo\":\"Dub Echo\",\"Space\":\"Space\",\"ENGINEX VIEW PRESET\":\"ENGINEX VIEW PRESET\",\"ENGINEX 视图预设\":\"ENGINEX VIEW PRESET\",\"ENGINEX 視圖預設\":\"ENGINEX VIEW PRESET\",\"PREAJUSTE DE VISTA ENGINEX\":\"ENGINEX VIEW PRESET\",\"Stems LAN renderer online:\":\"Stems LAN renderer online:\",\"局域网分轨主机在线：\":\"Stems LAN renderer online:\",\"區域網路分軌主機在線：\":\"Stems LAN renderer online:\",\"Renderizador LAN de Stems en línea:\":\"Stems LAN renderer online:\",\"Stems LAN renderer offline:\":\"Stems LAN renderer offline:\",\"局域网分轨主机离线：\":\"Stems LAN renderer offline:\",\"區域網路分軌主機離線：\":\"Stems LAN renderer offline:\",\"Renderizador LAN de Stems desconectado:\":\"Stems LAN renderer offline:\",\"On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.\":\"On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.\",\"本机分轨（基础音质）。如需高音质分轨，请在同一局域网的电脑上运行 EngineX Stems 服务。\":\"On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.\",\"本機分軌（基礎音質）。如需高音質分軌，請在同一區域網路的電腦上執行 EngineX Stems 服務。\":\"On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.\",\"Stems en el deck (calidad básica). Para mayor calidad, ejecuta EngineX Stems en un ordenador de la misma red.\":\"On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.\",\"High-quality stems:\":\"High-quality stems:\",\"高音质分轨：\":\"High-quality stems:\",\"高音質分軌：\":\"High-quality stems:\",\"Stems de alta calidad:\":\"High-quality stems:\",\"On-deck stems (basic quality): %1 only offers hpss, which is not used.\":\"On-deck stems (basic quality): %1 only offers hpss, which is not used.\",\"本机分轨（基础音质）：%1 只提供 hpss，不会使用。\":\"On-deck stems (basic quality): %1 only offers hpss, which is not used.\",\"本機分軌（基礎音質）：%1 只提供 hpss，不會使用。\":\"On-deck stems (basic quality): %1 only offers hpss, which is not used.\",\"Stems en el deck (calidad básica): %1 solo ofrece hpss, que no se utiliza.\":\"On-deck stems (basic quality): %1 only offers hpss, which is not used.\",\"For high-quality stems, that computer needs the htdemucs model.\":\"For high-quality stems, that computer needs the htdemucs model.\",\"如需高音质分轨，该电脑需要安装 htdemucs 模型。\":\"For high-quality stems, that computer needs the htdemucs model.\",\"如需高音質分軌，該電腦需要安裝 htdemucs 模型。\":\"For high-quality stems, that computer needs the htdemucs model.\",\"Para stems de alta calidad, ese ordenador necesita el modelo htdemucs.\":\"For high-quality stems, that computer needs the htdemucs model.\",\"~%1 min\":\"~%1 min\",\"约 %1 分钟\":\"~%1 min\",\"約 %1 分鐘\":\"~%1 min\",\"<1 min\":\"<1 min\",\"不到 1 分钟\":\"<1 min\",\"不到 1 分鐘\":\"<1 min\",\"Both decks are playing. Free one deck, then tap Stems again\":\"Both decks are playing. Free one deck, then tap Stems again\",\"两台都在播放，空出一台再点 Stems\":\"Both decks are playing. Free one deck, then tap Stems again\",\"兩台都在播放，空出一台再點 Stems\":\"Both decks are playing. Free one deck, then tap Stems again\",\"Los dos decks están sonando. Libera uno y vuelve a pulsar Stems\":\"Both decks are playing. Free one deck, then tap Stems again\",\"All decks are playing. Free one deck, then tap Stems again\":\"All decks are playing. Free one deck, then tap Stems again\",\"所有碟机都在播放，空出一台再点 Stems\":\"All decks are playing. Free one deck, then tap Stems again\",\"所有碟機都在播放，空出一台再點 Stems\":\"All decks are playing. Free one deck, then tap Stems again\",\"Todos los decks están sonando. Libera uno y vuelve a pulsar Stems\":\"All decks are playing. Free one deck, then tap Stems again\",\"Download failed\":\"Download failed\",\"下载失败\":\"Download failed\",\"下載失敗\":\"Download failed\",\"Descarga fallida\":\"Download failed\",\"Stem\":\"Stem\",\"Separar\":\"Stem\",\"Cue Countdown\":\"Cue Countdown\",\"热标拍数倒数\":\"Hot Cue Countdown\",\"熱標拍數倒數\":\"Hot Cue Countdown\",\"Cuenta atrás de Cue\":\"Cue Countdown\",\"Mixer Menu\":\"Mixer Menu\",\"混音台菜单\":\"Mixer Menu\",\"混音器選單\":\"Mixer Menu\",\"Menú del mezclador\":\"Mixer Menu\",\"Mixer Settings\":\"Mixer Settings\",\"混音台设置\":\"Mixer Settings\",\"混音器設定\":\"Mixer Settings\",\"Ajustes del mezclador\":\"Mixer Settings\",\"Channels\":\"Channels\",\"通道\":\"Channel\",\"Canales\":\"Channels\",\"Input\":\"Input\",\"输入\":\"Input\",\"輸入\":\"Input\",\"Entrada\":\"Input\",\"Player\":\"Player\",\"Reproductor\":\"Player\",\"Line In\":\"Line In\",\"线路输入\":\"Line In\",\"線路輸入\":\"Line In\",\"Entrada de línea\":\"Line In\",\"Engine\":\"Engine\",\"Shadow Deck Mode\":\"Shadow Deck Mode\",\"影子轨模式\":\"Shadow Deck Mode\",\"影子軌模式\":\"Shadow Deck Mode\",\"Modo Shadow Deck\":\"Shadow Deck Mode\",\"Auto: copyable tracks load locally like a local deck; uncopyable CDJ tracks show CDJ waveforms\":\"Auto: copyable tracks load locally like a local deck; uncopyable CDJ tracks show CDJ waveforms\",\"自动：对端曲目可拷贝时由本机加载（同本机显示）；无法拷贝时显示 CDJ 波形\":\"Auto: copyable tracks load locally like a local deck; uncopyable CDJ tracks show CDJ waveforms\",\"自動：對端曲目可複製時由本機載入（同本機顯示）；無法複製時顯示 CDJ 波形\":\"Auto: copyable tracks load locally like a local deck; uncopyable CDJ tracks show CDJ waveforms\",\"Auto: las pistas que se pueden copiar se cargan como en un deck local; las de CDJ que no se pueden copiar muestran la forma de onda del CDJ\":\"Auto: copyable tracks load locally like a local deck; uncopyable CDJ tracks show CDJ waveforms\",\"All Engine Mode: Engine loads every source and shows it exactly like a local deck\":\"All Engine Mode: Engine loads every source and shows it exactly like a local deck\",\"全部 Engine 模式：所有对端曲目均由本机加载，与本机显示一模一样\":\"All Engine Mode: Engine loads every source and shows it exactly like a local deck\",\"全部 Engine 模式：所有對端曲目均由本機載入，與本機顯示一模一樣\":\"All Engine Mode: Engine loads every source and shows it exactly like a local deck\",\"Modo todo Engine: Engine carga todas las fuentes y las muestra igual que un deck local\":\"All Engine Mode: Engine loads every source and shows it exactly like a local deck\",\"All CDJ Mode: no track is loaded for any source (CDJ / Pro DJ Link view)\":\"All CDJ Mode: no track is loaded for any source (CDJ / Pro DJ Link view)\",\"全部 CDJ 模式：不加载对端音频，一律显示 CDJ 式波形\":\"All CDJ Mode: no track is loaded for any source (CDJ / Pro DJ Link view)\",\"全部 CDJ 模式：不載入對端音訊，一律顯示 CDJ 式波形\":\"All CDJ Mode: no track is loaded for any source (CDJ / Pro DJ Link view)\",\"Modo todo CDJ: no se carga ninguna pista de ninguna fuente (vista CDJ / Pro DJ Link)\":\"All CDJ Mode: no track is loaded for any source (CDJ / Pro DJ Link view)\",\"All Engine Mode\":\"All Engine Mode\",\"全部 Engine 模式\":\"All Engine Mode\",\"Modo todo Engine\":\"All Engine Mode\",\"All CDJ Mode\":\"All CDJ Mode\",\"全部 CDJ 模式\":\"All CDJ Mode\",\"Modo todo CDJ\":\"All CDJ Mode\",\"All Engine Mode: no CDJ waveform on Line In\":\"All Engine Mode: no CDJ waveform on Line In\",\"全部 Engine 模式下 Line In 不显示 CDJ 波形\":\"All Engine Mode: no CDJ waveform on Line In\",\"全部 Engine 模式下 Line In 不顯示 CDJ 波形\":\"All Engine Mode: no CDJ waveform on Line In\",\"Modo todo Engine: sin forma de onda de CDJ en la entrada de línea\":\"All Engine Mode: no CDJ waveform on Line In\",\"Downloading\":\"Downloading\",\"Descargando\":\"Downloading\",\"Loading\":\"Loading\",\"正在加载\":\"Loading\",\"正在載入\":\"Loading\",\"Cargando\":\"Loading\",\"Waiting for source analysis\":\"Waiting for source analysis\",\"等待源碟机分析波形\":\"Waiting for source analysis\",\"等待來源碟機分析波形\":\"Waiting for source analysis\",\"Esperando el análisis de la fuente\":\"Waiting for source analysis\",\"Failed to open file within appropriate time.\":\"Failed to open file within appropriate time.\",\"未能在规定时间内打开文件。\":\"Failed to open file within appropriate time.\",\"未能在規定時間內開啟檔案。\":\"Failed to open file within appropriate time.\",\"No se pudo abrir el archivo a tiempo.\":\"Failed to open file within appropriate time.\",\"Could not load via network.\":\"Could not load via network.\",\"无法通过网络加载。\":\"Could not load via network.\",\"無法透過網路載入。\":\"Could not load via network.\",\"No se pudo cargar por la red.\":\"Could not load via network.\",\"Retrying…\":\"Retrying…\",\"正在重试…\":\"Retrying…\",\"正在重試…\":\"Retrying…\",\"Reintentando…\":\"Retrying…\",\"Streaming: no file to copy from CDJ.\":\"Streaming: no file to copy from CDJ.\",\"流媒体：CDJ 无文件可拷贝。\":\"Streaming: no file to copy from CDJ.\",\"串流：CDJ 無檔案可複製。\":\"Streaming: no file to copy from CDJ.\",\"Streaming: no hay archivo que copiar del CDJ.\":\"Streaming: no file to copy from CDJ.\",\"rekordbox Link: no file to copy from CDJ.\":\"rekordbox Link: no file to copy from CDJ.\",\"rekordbox Link：CDJ 无文件可拷贝。\":\"rekordbox Link: no file to copy from CDJ.\",\"rekordbox Link：CDJ 無檔案可複製。\":\"rekordbox Link: no file to copy from CDJ.\",\"rekordbox Link: no hay archivo que copiar del CDJ.\":\"rekordbox Link: no file to copy from CDJ.\",\"CD or 2nd USB: no file to copy from CDJ.\":\"CD or 2nd USB: no file to copy from CDJ.\",\"CD 或第二 USB：CDJ 无文件可拷贝。\":\"CD or 2nd USB: no file to copy from CDJ.\",\"CD 或第二 USB：CDJ 無檔案可複製。\":\"CD or 2nd USB: no file to copy from CDJ.\",\"CD o 2.º USB: no hay archivo que copiar del CDJ.\":\"CD or 2nd USB: no file to copy from CDJ.\",\"Restart Engine to apply? Playback will stop.\":\"Restart Engine to apply? Playback will stop.\",\"需要重启 Engine，播放会中断。\":\"Restart Engine to apply? Playback will stop.\",\"需要重新啟動 Engine，播放會中斷。\":\"Restart Engine to apply? Playback will stop.\",\"¿Reiniciar Engine para aplicarlo? La reproducción se detendrá.\":\"Restart Engine to apply? Playback will stop.\",\"PERFORMANCE LAYOUT\":\"PERFORMANCE LAYOUT\",\"演出布局\":\"PERFORMANCE LAYOUT\",\"演出配置\":\"PERFORMANCE LAYOUT\",\"DISPOSICIÓN DE ACTUACIÓN\":\"PERFORMANCE LAYOUT\",\"DECK BEHAVIOR\":\"DECK BEHAVIOR\",\"碟机行为\":\"DECK BEHAVIOR\",\"碟機行為\":\"DECK BEHAVIOR\",\"COMPORTAMIENTO DEL DECK\":\"DECK BEHAVIOR\",\"Deck Type\":\"Deck Type\",\"碟机视图\":\"Deck Type\",\"碟機視圖\":\"Deck Type\",\"Tipo de deck\":\"Deck Type\",\"Deck Layout\":\"Deck Layout\",\"碟机排列\":\"Deck Layout\",\"碟機排列\":\"Deck Layout\",\"Disposición de decks\":\"Deck Layout\",\"Performance Library\":\"Performance Library\",\"同屏曲库\":\"Performance Library\",\"同屏曲庫\":\"Performance Library\",\"Biblioteca de actuación\":\"Performance Library\",\"Main FX\":\"Main FX\",\"主效果栏\":\"Main FX\",\"主效果欄\":\"Main FX\",\"FX principales\":\"Main FX\",\"Pitch Bend → Beat Jump\":\"Pitch Bend → Beat Jump\",\"Pitch Bend 按键改为 Beat Jump\":\"Pitch Bend → Beat Jump\",\"Pitch Bend 按鍵改為 Beat Jump\":\"Pitch Bend → Beat Jump\",\"FX Slot 1\":\"FX Slot 1\",\"FX 槽位 1\":\"FX Slot 1\",\"Ranura FX 1\":\"FX Slot 1\",\"FX Slot 2\":\"FX Slot 2\",\"FX 槽位 2\":\"FX Slot 2\",\"Ranura FX 2\":\"FX Slot 2\",\"FX Slot 3\":\"FX Slot 3\",\"FX 槽位 3\":\"FX Slot 3\",\"Ranura FX 3\":\"FX Slot 3\",\"FX Slot 4\":\"FX Slot 4\",\"FX 槽位 4\":\"FX Slot 4\",\"Ranura FX 4\":\"FX Slot 4\",\"Enable for Dual Deck\":\"Enable for Dual Deck\",\"启用双层播放\":\"Enable for Dual Deck\",\"啟用雙層播放\":\"Enable for Dual Deck\",\"Activar para doble deck\":\"Enable for Dual Deck\",\"Deck Swap\":\"Deck Swap\",\"左右层互换\":\"Deck Swap\",\"左右層互換\":\"Deck Swap\",\"Intercambio de decks\":\"Deck Swap\",\"X Fader\":\"X Fader\",\"交叉推子\":\"Crossfader\",\"交叉推桿\":\"Crossfader\",\"X-Fader\":\"X Fader\",\"X Fader Contour\":\"X Fader Contour\",\"交叉推子曲线\":\"X-Fader Contour\",\"交叉推桿曲線\":\"X-Fader Contour\",\"Curva del crossfader\":\"X-Fader Contour\",\"Stop Time\":\"Stop Time\",\"停盘时间\":\"Stop Time\",\"停盤時間\":\"Stop Time\",\"Tiempo de parada\":\"Stop Time\",\"FAST\":\"FAST\",\"快\":\"Fast\",\"RÁPIDO\":\"FAST\",\"SLOW\":\"SLOW\",\"慢\":\"SLOW\",\"LENTO\":\"SLOW\",\"Split Cue\":\"Split Cue\",\"分离监听\":\"Split Cue\",\"分離監聽\":\"Split Cue\",\"Cue dividido\":\"Split Cue\",\"Software FX\":\"Software FX\",\"软件效果\":\"Software FX\",\"軟體效果\":\"Software FX\",\"FX de software\":\"Software FX\",\"Open Recording\":\"Open Recording\",\"打开录音\":\"Open Recording\",\"開啟錄音\":\"Open Recording\",\"Abrir grabación\":\"Open Recording\",\"Mic\":\"Mic\",\"麦克风\":\"Microphone\",\"麥克風\":\"Microphone\",\"Mic / Aux\":\"Mic / Aux\",\"麦克风 / Aux\":\"Mic / Aux\",\"麥克風 / Aux\":\"Mic / Aux\",\"Cue/Loop Quantization\":\"Cue/Loop Quantization\",\"Cue/Loop 量化精度\":\"Cue/Loop Quantization\",\"Cuantización de Cue/Loop\":\"Cue/Loop Quantization\",\"Link Beat Jump / Loop Size Controls\":\"Link Beat Jump / Loop Size Controls\",\"联动节拍跳跃与 Loop 长度\":\"Link Beat Jump / Loop Size Controls\",\"連動節拍跳躍與 Loop 長度\":\"Link Beat Jump / Loop Size Controls\",\"Vincular controles de Beat Jump / tamaño de loop\":\"Link Beat Jump / Loop Size Controls\",\"Smart Loops\":\"Smart Loops\",\"智能 Loop\":\"Smart Loops\",\"智慧 Loop\":\"Smart Loops\",\"Loops inteligentes\":\"Smart Loops\",\"Move Cue to Loop In\":\"Move Cue to Loop In\",\"Cue 移至 Loop 起点\":\"Move Cue to Loop In\",\"Cue 移至 Loop 起點\":\"Move Cue to Loop In\",\"Mover Cue al Loop In\":\"Move Cue to Loop In\",\"Hot Cue Countdown\":\"Hot Cue Countdown\",\"Cuenta atrás de Hot Cue\":\"Hot Cue Countdown\",\"Collection Browse Behavior\":\"Collection Browse Behavior\",\"曲库浏览方式\":\"Collection Browse Behavior\",\"曲庫瀏覽方式\":\"Collection Browse Behavior\",\"Comportamiento al explorar la colección\":\"Collection Browse Behavior\",\"Track Overview Style\":\"Track Overview Style\",\"曲目概览样式\":\"Track Overview Style\",\"曲目概覽樣式\":\"Track Overview Style\",\"Estilo del resumen de pista\":\"Track Overview Style\",\"Stems List\":\"Stems List\",\"Stems 分轨列表\":\"Stems List\",\"Stems 分軌列表\":\"Stems List\",\"Lista de Stems\":\"Stems List\",\"Contour\":\"Contour\",\"Curva\":\"Contour\",\"X-Fader Cut In Length Left\":\"X-Fader Cut In Length Left\",\"交叉推子左侧切入行程\":\"X-Fader Cut In Length Left\",\"交叉推桿左側切入行程\":\"X-Fader Cut In Length Left\",\"Corte del crossfader izquierdo\":\"X-Fader Cut In Length Left\",\"X-Fader Cut In Length Right\":\"X-Fader Cut In Length Right\",\"交叉推子右侧切入行程\":\"X-Fader Cut In Length Right\",\"交叉推桿右側切入行程\":\"X-Fader Cut In Length Right\",\"Corte del crossfader derecho\":\"X-Fader Cut In Length Right\",\"EQ Type\":\"EQ Type\",\"均衡器类型\":\"EQ Type\",\"等化器類型\":\"EQ Type\",\"Tipo de EQ\":\"EQ Type\",\"ISO EQ Low Xover\":\"ISO EQ Low Xover\",\"ISO 低频分频点\":\"ISO EQ Low Xover\",\"ISO 低頻分頻點\":\"ISO EQ Low Xover\",\"Corte bajo del EQ ISO\":\"ISO EQ Low Xover\",\"ISO EQ High Xover\":\"ISO EQ High Xover\",\"ISO 高频分频点\":\"ISO EQ High Xover\",\"ISO 高頻分頻點\":\"ISO EQ High Xover\",\"Corte alto del EQ ISO\":\"ISO EQ High Xover\",\"Filter Resonance\":\"Filter Resonance\",\"滤波器谐振\":\"Filter Resonance\",\"濾波器諧振\":\"Filter Resonance\",\"Resonancia del filtro\":\"Filter Resonance\",\"Filter Extreme Type\":\"Filter Extreme Type\",\"滤波极值行为\":\"Extreme Type\",\"濾波極值行為\":\"Extreme Type\",\"Tipo de extremo del filtro\":\"Filter Extreme Type\",\"Aux EQ\":\"Aux EQ\",\"Aux 均衡器\":\"Aux EQ\",\"Aux 等化器\":\"Aux EQ\",\"EQ de Aux\":\"Aux EQ\",\"Smart Headphone Cue\":\"Smart Headphone Cue\",\"智能耳机监听\":\"Smart Headphone Cue\",\"智慧耳機監聽\":\"Smart Headphone Cue\",\"Cue de auriculares inteligente\":\"Smart Headphone Cue\",\"Split Cue Output\":\"Split Cue Output\",\"分离监听输出\":\"Split Cue Output\",\"分離監聽輸出\":\"Split Cue Output\",\"Salida de Cue dividido\":\"Split Cue Output\",\"Sum Main Out to Mono\":\"Sum Main Out to Mono\",\"主输出合并单声道\":\"Sum Main Out to Mono\",\"主輸出合併單聲道\":\"Sum Main Out to Mono\",\"Salida master en mono\":\"Sum Main Out to Mono\",\"BPM Effects\":\"BPM Effects\",\"节拍效果 (BPM FX)\":\"BPM Effects\",\"節拍效果 (BPM FX)\":\"BPM Effects\",\"Efectos BPM\":\"BPM Effects\",\"Effect Select Behavior\":\"Effect Select Behavior\",\"效果切换行为\":\"Effect Select Behavior\",\"效果切換行為\":\"Effect Select Behavior\",\"Comportamiento al elegir efecto\":\"Effect Select Behavior\",\"Mirror Favorite FX Banks\":\"Mirror Favorite FX Banks\",\"镜像常用效果组\":\"Mirror Favorite FX Banks\",\"鏡像常用效果組\":\"Mirror Favorite FX Banks\",\"Reflejar bancos de FX favoritos\":\"Mirror Favorite FX Banks\",\"Sweep Effects\":\"Sweep Effects\",\"滤波效果 (Sweep FX)\":\"Sweep Effects\",\"濾波效果 (Sweep FX)\":\"Sweep Effects\",\"Efectos de barrido\":\"Sweep Effects\",\"FX Noise Volume\":\"FX Noise Volume\",\"Noise 效果音量\":\"FX Noise Volume\",\"Volumen del ruido de FX\":\"FX Noise Volume\",\"Fader Effects\":\"Fader Effects\",\"推子效果 (Fader FX)\":\"Fader Effects\",\"推桿效果 (Fader FX)\":\"Fader Effects\",\"Efectos de fader\":\"Fader Effects\",\"Disarm After Trigger\":\"Disarm After Trigger\",\"触发后自动解除\":\"Disarm After Trigger\",\"觸發後自動解除\":\"Disarm After Trigger\",\"Desarmar tras disparar\":\"Disarm After Trigger\",\"Reset Effects to Default Settings\":\"Reset Effects to Default Settings\",\"恢复效果默认设置\":\"Reset Effects to Default Settings\",\"恢復效果預設設定\":\"Reset Effects to Default Settings\",\"Restablecer efectos a valores predeterminados\":\"Reset Effects to Default Settings\",\"Jump −\":\"Jump −\",\"跳拍 −\":\"Jump −\",\"Salto −\":\"Jump −\",\"Jump +\":\"Jump +\",\"跳拍 +\":\"Jump +\",\"Salto +\":\"Jump +\",\"Sweep FX\":\"Sweep FX\",\"滤波效果\":\"Sweep FX\",\"濾波效果\":\"Sweep FX\",\"FX de barrido\":\"Sweep FX\",\"Resonance\":\"Resonance\",\"谐振\":\"Resonance\",\"諧振\":\"Resonance\",\"Resonancia\":\"Resonance\",\"PX Delay Time Mode\":\"PX Delay Time Mode\",\"先锋效果延时模式 (PX)\":\"PX Delay Time Mode\",\"先鋒效果延遲模式 (PX)\":\"PX Delay Time Mode\",\"Modo de tiempo de delay PX\":\"PX Delay Time Mode\",\"PX Delay Time (ms)\":\"PX Delay Time (ms)\",\"先锋效果延时 (ms)\":\"PX Delay Time (ms)\",\"先鋒效果延遲 (ms)\":\"PX Delay Time (ms)\",\"Tiempo de delay PX (ms)\":\"PX Delay Time (ms)\",\"Spiral / Pitch Echo / Dub Echo only; stock Beat FX stay in beats\":\"Spiral / Pitch Echo / Dub Echo only; stock Beat FX stay in beats\",\"仅作用于 Spiral / Pitch Echo / Dub Echo；原厂效果仍按节拍同步\":\"Spiral / Pitch Echo / Dub Echo only; stock Beat FX stay in beats\",\"僅作用於 Spiral / Pitch Echo / Dub Echo；原廠效果仍依節拍同步\":\"Spiral / Pitch Echo / Dub Echo only; stock Beat FX stay in beats\",\"Solo Spiral / Pitch Echo / Dub Echo; los Beat FX originales siguen en beats\":\"Spiral / Pitch Echo / Dub Echo only; stock Beat FX stay in beats\",\"Default (Off)\":\"Default (Off)\",\"默认（关闭）\":\"Default (Off)\",\"預設（關閉）\":\"Default (Off)\",\"Predeterminado (desactivado)\":\"Default (Off)\",\"Milliseconds (ms)\":\"Milliseconds (ms)\",\"毫秒（ms）\":\"Milliseconds (ms)\",\"Milisegundos\":\"Milliseconds (ms)\",\"Time (ms)\":\"Time (ms)\",\"时间（ms）\":\"Time (ms)\",\"時間（ms）\":\"Time (ms)\",\"Tiempo (ms)\":\"Time (ms)\",\"OFFLINE · \":\"OFFLINE · \",\"离线 · \":\"OFFLINE · \",\"離線 · \":\"OFFLINE · \",\"SIN CONEXIÓN · \":\"OFFLINE · \",\"REMOTE\":\"REMOTE\",\"仅曲目信息\":\"REMOTE\",\"僅曲目資訊\":\"REMOTE\",\"REMOTO\":\"REMOTE\",\"OVERVIEW\":\"OVERVIEW\",\"概览波形\":\"OVERVIEW\",\"概覽波形\":\"OVERVIEW\",\"RESUMEN\":\"OVERVIEW\",\"Loading…\":\"Loading…\",\"Layer A\":\"Layer A\",\"Layer B\":\"Layer B\",\"Deck 3/4\":\"Deck 3/4\",\"碟机 3/4\":\"Deck 3/4\",\"碟機 3/4\":\"Deck 3/4\",\"DECK \":\"DECK \",\"碟机 \":\"PLAYER \",\"碟機 \":\"PLAYER \",\"PLAYER \":\"PLAYER \",\"REPRODUCTOR \":\"PLAYER \",\"ENGINE CONNECT\":\"ENGINE CONNECT\",\"CHANNEL ASSIGNMENT\":\"CHANNEL ASSIGNMENT\",\"通道分配\":\"CHANNEL ASSIGNMENT\",\"ASIGNACIÓN DE CANALES\":\"CHANNEL ASSIGNMENT\",\"None\":\"None\",\"无\":\"None\",\"無\":\"None\",\"Ninguno\":\"None\",\"MUTE\":\"MUTE\",\"静音\":\"MUTE\",\"靜音\":\"MUTE\",\"LATCH\":\"LATCH\",\"锁定\":\"Lock\",\"鎖定\":\"Lock\",\"Extreme Type\":\"Extreme Type\",\"Tipo de extremo\":\"Extreme Type\",\"Volume\":\"Volume\",\"音量\":\"Volume\",\"Volumen\":\"Volume\",\"Crossfader\":\"Crossfader\",\"Crossfader Reverse\":\"Crossfader Reverse\",\"反转交叉推子\":\"Crossfader Reverse\",\"反轉交叉推桿\":\"Crossfader Reverse\",\"Invertir crossfader\":\"Crossfader Reverse\",\"Microphone\":\"Microphone\",\"Micrófono\":\"Microphone\",\"Output\":\"Output\",\"输出\":\"Output\",\"輸出\":\"Output\",\"Salida\":\"Output\",\"Computer\":\"Computer\",\"电脑\":\"Computer\",\"電腦\":\"Computer\",\"Ordenador\":\"Computer\",\"Crossfader Assign\":\"Crossfader Assign\",\"交叉推子分配\":\"Crossfader Assign\",\"交叉推桿分配\":\"Crossfader Assign\",\"Asignación al crossfader\":\"Crossfader Assign\",\"FX Assign\":\"FX Assign\",\"效果器分配\":\"FX Assign\",\"Asignación de FX\":\"FX Assign\",\"X-Fader Contour\":\"X-Fader Contour\",\"Fader Start Left\":\"Fader Start Left\",\"左侧推子启动\":\"Fader Start Left\",\"左側推桿啟動\":\"Fader Start Left\",\"Fader Start izquierdo\":\"Fader Start Left\",\"Fader Start Right\":\"Fader Start Right\",\"右侧推子启动\":\"Fader Start Right\",\"右側推桿啟動\":\"Fader Start Right\",\"Fader Start derecho\":\"Fader Start Right\",\"General\":\"General\",\"常规\":\"General\",\"一般\":\"General\",\"Routing\":\"Routing\",\"输出路由\":\"Routing\",\"輸出路由\":\"Routing\",\"Enrutamiento\":\"Routing\",\"Main VU Meter\":\"Main VU Meter\",\"主输出电平表\":\"Main VU Meter\",\"主輸出電平表\":\"Main VU Meter\",\"Vúmetro master\":\"Main VU Meter\",\"Main Output Boost\":\"Main Output Boost\",\"主输出增益\":\"Main Output Boost\",\"主輸出增益\":\"Main Output Boost\",\"Refuerzo de la salida master\":\"Main Output Boost\",\"Send to Zone Out\":\"Send to Zone Out\",\"发送至副区输出\":\"Send to Zone Out\",\"傳送至副區輸出\":\"Send to Zone Out\",\"Enviar a salida de zona\":\"Send to Zone Out\",\"Anti-Feedback\":\"Anti-Feedback\",\"啸叫抑制\":\"Feedback Suppressor\",\"回授抑制\":\"Feedback Suppressor\",\"Antirrealimentación\":\"Anti-Feedback\",\"Feedback Suppressor\":\"Feedback Suppressor\",\"Supresor de realimentación\":\"Feedback Suppressor\",\"Talkover Level\":\"Talkover Level\",\"Talkover 衰减量\":\"Talkover Level\",\"Talkover 衰減量\":\"Talkover Level\",\"Nivel de Talkover\":\"Talkover Level\",\"Talkover Resume\":\"Talkover Resume\",\"Talkover 恢复速度\":\"Talkover Resume\",\"Talkover 恢復速度\":\"Talkover Resume\",\"Recuperación de Talkover\":\"Talkover Resume\",\"Send to\":\"Send to\",\"发送至\":\"Send to\",\"傳送至\":\"Send to\",\"Enviar a\":\"Send to\",\"Send to Speakers\":\"Send to Speakers\",\"发送至主音箱\":\"Send to Speakers\",\"傳送至主喇叭\":\"Send to Speakers\",\"Enviar a altavoces\":\"Send to Speakers\",\"Send to Booth\":\"Send to Booth\",\"发送至监听音箱\":\"Send to Booth\",\"傳送至監聽喇叭\":\"Send to Booth\",\"Enviar a cabina\":\"Send to Booth\",\"Send to Booth & Speakers\":\"Send to Booth & Speakers\",\"发送至监听与主音箱\":\"Send to Booth & Speakers\",\"傳送至監聽與主喇叭\":\"Send to Booth & Speakers\",\"Enviar a cabina y altavoces\":\"Send to Booth & Speakers\",\"Send to Headphones\":\"Send to Headphones\",\"发送至耳机\":\"Send to Headphones\",\"傳送至耳機\":\"Send to Headphones\",\"Enviar a auriculares\":\"Send to Headphones\",\"Send to Zone\":\"Send to Zone\",\"发送至副区\":\"Send to Zone\",\"傳送至副區\":\"Send to Zone\",\"Enviar a zona\":\"Send to Zone\",\"View %1\":\"View %1\",\"视图 %1\":\"View %1\",\"視圖 %1\":\"View %1\",\"Vista %1\":\"View %1\",\"Dismiss\":\"Dismiss\",\"Descartar\":\"Dismiss\",\"Authorize\":\"Authorize\",\"授权\":\"Authorize\",\"授權\":\"Authorize\",\"Autorizar\":\"Authorize\",\"Start your journey\":\"Start your journey\",\"开始使用\":\"Start your journey\",\"開始使用\":\"Start your journey\",\"Empezar\":\"Start your journey\",\"Clear Stem Render Queue?\":\"Clear Stem Render Queue?\",\"清空 Stems 分轨队列？\":\"Clear Stem Render Queue?\",\"清空 Stems 分軌佇列？\":\"Clear Stem Render Queue?\",\"¿Vaciar la cola de Stems?\":\"Clear Stem Render Queue?\",\"Clearing the render will clear queued stem tracks and stop any rendering in progress.\":\"Clearing the render will clear queued stem tracks and stop any rendering in progress.\",\"清空后将移除排队中的曲目并停止当前正在进行的 Stems 分轨。\":\"Clearing the render will clear queued stem tracks and stop any rendering in progress.\",\"清空後將移除排隊中的曲目並停止目前進行中的 Stems 分軌。\":\"Clearing the render will clear queued stem tracks and stop any rendering in progress.\",\"Vaciar la cola eliminará las pistas de Stems en espera y detendrá cualquier renderizado en curso.\":\"Clearing the render will clear queued stem tracks and stop any rendering in progress.\",\"Please connect to the internet to sync the time.\":\"Please connect to the internet to sync the time.\",\"请连接网络以同步时间。\":\"Please connect to the internet to sync the time.\",\"請連線至網路以同步時間。\":\"Please connect to the internet to sync the time.\",\"Conéctate a internet para sincronizar la hora.\":\"Please connect to the internet to sync the time.\",\"Failed to set Time Zone.\":\"Failed to set Time Zone.\",\"设置时区失败。\":\"Failed to set Time Zone.\",\"設定時區失敗。\":\"Failed to set Time Zone.\",\"No se pudo ajustar la zona horaria.\":\"Failed to set Time Zone.\",\"Deck 1\":\"Deck 1\",\"碟机 1\":\"Deck 1\",\"碟機 1\":\"Deck 1\",\"Deck 2\":\"Deck 2\",\"碟机 2\":\"Deck 2\",\"碟機 2\":\"Deck 2\",\"Deck 3\":\"Deck 3\",\"碟机 3\":\"Deck 3\",\"碟機 3\":\"Deck 3\",\"Deck 4\":\"Deck 4\",\"碟机 4\":\"Deck 4\",\"碟機 4\":\"Deck 4\",\"Channel 1\":\"Channel 1\",\"通道 1\":\"Ch 1\",\"Canal 1\":\"Channel 1\",\"Channel 2\":\"Channel 2\",\"通道 2\":\"Ch 2\",\"Canal 2\":\"Channel 2\",\"Channel 3\":\"Channel 3\",\"通道 3\":\"Ch 3\",\"Canal 3\":\"Channel 3\",\"Channel 4\":\"Channel 4\",\"通道 4\":\"Ch 4\",\"Canal 4\":\"Channel 4\",\"Ch 1\":\"Ch 1\",\"Can 1\":\"Ch 1\",\"Ch 2\":\"Ch 2\",\"Can 2\":\"Ch 2\",\"Ch 3\":\"Ch 3\",\"Can 3\":\"Ch 3\",\"Ch 4\":\"Ch 4\",\"Can 4\":\"Ch 4\",\"Classic\":\"Classic\",\"经典\":\"Classic\",\"經典\":\"Classic\",\"Clásico\":\"Classic\",\"Wave\":\"Wave\",\"波形模式\":\"Wave\",\"Onda\":\"Wave\",\"Art\":\"Art\",\"封面模式\":\"Art\",\"Carátula\":\"Art\",\"Single\":\"Single\",\"单层\":\"Single\",\"單層\":\"Single\",\"Simple\":\"Single\",\"Dual (Stacked)\":\"Dual (Stacked)\",\"双层（上下）\":\"Dual (Stacked)\",\"雙層（上下）\":\"Dual (Stacked)\",\"Doble (apilado)\":\"Dual (Stacked)\",\"Dual (Grouped)\":\"Dual (Grouped)\",\"双层（并排）\":\"Dual (Grouped)\",\"雙層（並排）\":\"Dual (Grouped)\",\"Doble (agrupado)\":\"Dual (Grouped)\",\"Dual\":\"Dual\",\"双轨\":\"Dual\",\"雙軌\":\"Dual\",\"Doble\":\"Dual\",\"Quad\":\"Quad\",\"四轨\":\"Quad\",\"四軌\":\"Quad\",\"Cuádruple\":\"Quad\",\"2 Decks\":\"2 Decks\",\"2 轨\":\"2 Decks\",\"2 軌\":\"2 Decks\",\"2 decks\":\"2 Decks\",\"4 Decks\":\"4 Decks\",\"4 轨\":\"4 Decks\",\"4 軌\":\"4 Decks\",\"4 decks\":\"4 Decks\",\"2 Waveforms\":\"2 Waveforms\",\"2 条波形\":\"2 Waveforms\",\"2 條波形\":\"2 Waveforms\",\"2 ondas\":\"2 Waveforms\",\"4 Waveforms\":\"4 Waveforms\",\"4 条波形\":\"4 Waveforms\",\"4 條波形\":\"4 Waveforms\",\"4 ondas\":\"4 Waveforms\",\"Horizontal\":\"Horizontal\",\"横向\":\"Horizontal\",\"橫向\":\"Horizontal\",\"Vertical\":\"Vertical\",\"纵向\":\"Vertical\",\"縱向\":\"Vertical\",\"Regular\":\"Regular\",\"正常\":\"Regular\",\"Sin cambiar\":\"Regular\",\"Swapped\":\"Swapped\",\"互换\":\"Swapped\",\"互換\":\"Swapped\",\"Intercambiado\":\"Swapped\",\"Save to my drive\":\"Save to my drive\",\"保存到 U 盘\":\"Save to my drive\",\"儲存至隨身碟\":\"Save to my drive\",\"Guardar en mi unidad\":\"Save to my drive\",\"Saved\":\"Saved\",\"已保存\":\"Saved\",\"已儲存\":\"Saved\",\"Guardado\":\"Saved\",\"Load drive profile to device?\":\"Load drive profile to device?\",\"将 U 盘中的配置加载到本机？\":\"Load drive profile to device?\",\"將隨身碟中的設定檔載入至本機？\":\"Load drive profile to device?\",\"¿Cargar en el dispositivo el perfil de la unidad?\":\"Load drive profile to device?\",\"Normal\":\"Normal\",\"Instant\":\"Instant\",\"Instantáneo\":\"Instant\",\"Motor Torque\":\"Motor Torque\",\"转盘扭矩\":\"Motor Torque\",\"轉盤扭力\":\"Motor Torque\",\"Par del motor\":\"Motor Torque\",\"Cue Position\":\"Cue Position\",\"Cue 点\":\"Cue Position\",\"Cue 點\":\"Cue Position\",\"Posición Cue\":\"Cue Position\",\"Track Start\":\"Track Start\",\"曲目开头\":\"Track Start\",\"曲目開頭\":\"Track Start\",\"Inicio de pista\":\"Track Start\",\"Censor\":\"Censor\",\"消音倒放\":\"Censor\",\"Acapella/Instrumental FX\":\"Acapella/Instrumental FX\",\"人声/伴奏分轨效果\":\"Acapella/Instrumental FX\",\"人聲/伴奏分軌效果\":\"Acapella/Instrumental FX\",\"FX Acapella/Instrumental\":\"Acapella/Instrumental FX\",\"Primary\":\"Primary\",\"主按钮\":\"Primary\",\"主按鈕\":\"Primary\",\"Principal\":\"Primary\",\"Min\":\"Min\",\"最低\":\"Min\",\"Mín.\":\"Min\",\"Bar\":\"Bar\",\"小节\":\"Bar\",\"小節\":\"Bar\",\"Compás\":\"Bar\",\"Beat\":\"Beat\",\"节拍\":\"Beat\",\"節拍\":\"Beat\",\"Tempo\":\"Tempo\",\"速度\":\"Tempo\",\"Toggle\":\"Toggle\",\"直接切换\":\"Toggle\",\"直接切換\":\"Toggle\",\"Alternar\":\"Toggle\",\"Shift Disable\":\"Shift Disable\",\"Shift 关闭\":\"Shift Disable\",\"Shift 關閉\":\"Shift Disable\",\"Desactivar con Shift\":\"Shift Disable\",\"Pitch Bend\":\"Pitch Bend\",\"变速微调\":\"Pitch Bend\",\"變速微調\":\"Pitch Bend\",\"Range\":\"Range\",\"Rango\":\"Range\",\"Fixed\":\"Fixed\",\"固定\":\"Fixed\",\"Fijo\":\"Fixed\",\"Progressive\":\"Progressive\",\"渐进\":\"Progressive\",\"漸進\":\"Progressive\",\"Progresivo\":\"Progressive\",\"Strict\":\"Strict\",\"严格\":\"Strict\",\"嚴格\":\"Strict\",\"Estricto\":\"Strict\",\"Fuzzy\":\"Fuzzy\",\"宽松\":\"Fuzzy\",\"寬鬆\":\"Fuzzy\",\"Aproximado\":\"Fuzzy\",\"Momentary\":\"Momentary\",\"按住播放\":\"Momentary\",\"Momentáneo\":\"Momentary\",\"Trigger\":\"Trigger\",\"触发\":\"Trigger\",\"觸發\":\"Trigger\",\"Disparo\":\"Trigger\",\"Reloop\":\"Reloop\",\"重新循环\":\"Reloop\",\"重新循環\":\"Reloop\",\"Disable\":\"Disable\",\"停用\":\"Disable\",\"Desactivar\":\"Disable\",\"Enable\":\"Enable\",\"仅激活\":\"Enable\",\"僅啟用\":\"Enable\",\"Activar\":\"Enable\",\"Filename\":\"Filename\",\"文件名\":\"Filename\",\"檔案名稱\":\"Filename\",\"Nombre de archivo\":\"Filename\",\"Metadata\":\"Metadata\",\"内嵌标签\":\"Metadata\",\"內嵌標籤\":\"Metadata\",\"Metadatos\":\"Metadata\",\"Static\":\"Static\",\"静态\":\"Static\",\"靜態\":\"Static\",\"Estático\":\"Static\",\"Dynamic\":\"Dynamic\",\"动态\":\"Dynamic\",\"動態\":\"Dynamic\",\"Dinámico\":\"Dynamic\",\"Beat Phase\":\"Beat Phase\",\"节拍相位\":\"Beat Phase\",\"節拍相位\":\"Beat Phase\",\"Fase del beat\":\"Beat Phase\",\"Beat Keeper\":\"Beat Keeper\",\"四拍指示\":\"Beat Keeper\",\"Half\":\"Half\",\"半幅\":\"Half\",\"Mitad\":\"Half\",\"Full\":\"Full\",\"全幅\":\"Full\",\"Completo\":\"Full\",\"Long Press\":\"Long Press\",\"长按\":\"Long Press\",\"長按\":\"Long Press\",\"Pulsación larga\":\"Long Press\",\"Sharps\":\"Sharps\",\"升号 (♯)\":\"Sharps\",\"升記號 (♯)\":\"Sharps\",\"Sostenidos\":\"Sharps\",\"Flats\":\"Flats\",\"降号 (♭)\":\"Flats\",\"降記號 (♭)\":\"Flats\",\"Bemoles\":\"Flats\",\"Match\":\"Match\",\"完全相同\":\"Match\",\"Compatible\":\"Compatible\",\"兼容调性\":\"Compatible\",\"相容調性\":\"Compatible\",\"Smart\":\"Smart\",\"智能\":\"Smart\",\"智慧\":\"Smart\",\"Inteligente\":\"Smart\",\"15m\":\"15m\",\"15 分钟\":\"15m\",\"15 分鐘\":\"15m\",\"15 min\":\"15m\",\"30m\":\"30m\",\"30 分钟\":\"30m\",\"30 分鐘\":\"30m\",\"30 min\":\"30m\",\"60m\":\"60m\",\"60 分钟\":\"60m\",\"60 分鐘\":\"60m\",\"60 min\":\"60m\",\"MPCe LED Bloom\":\"MPCe LED Bloom\",\"MPCe 打击垫光晕\":\"MPCe LED Bloom\",\"MPCe 打擊墊光暈\":\"MPCe LED Bloom\",\"Remove Stems Support\":\"Remove Stems Support\",\"移除 Stems 分轨组件\":\"Remove Stems Support\",\"移除 Stems 分軌組件\":\"Remove Stems Support\",\"Quitar soporte de Stems\":\"Remove Stems Support\",\"Download Stems Support\":\"Download Stems Support\",\"下载 Stems 分轨组件\":\"Download Stems Support\",\"下載 Stems 分軌組件\":\"Download Stems Support\",\"Descargar soporte de Stems\":\"Download Stems Support\",\"Remove\":\"Remove\",\"移除\":\"Remove\",\"Quitar\":\"Remove\",\"Download\":\"Download\",\"下载\":\"Download\",\"下載\":\"Download\",\"Descargar\":\"Download\",\"Main\":\"Main\",\"主输出\":\"Main\",\"主輸出\":\"Main\",\"Master\":\"Main\",\"Channel\":\"Channel\",\"Canal\":\"Channel\",\"Playlist Deck Crossfade Time\":\"Playlist Deck Crossfade Time\",\"歌单混音过渡时间\":\"Playlist Deck Crossfade Time\",\"歌單混音過渡時間\":\"Playlist Deck Crossfade Time\",\"Tiempo de crossfade del Playlist Deck\":\"Playlist Deck Crossfade Time\",\"Isolate\":\"Isolate\",\"隔离 (ISO)\":\"Isolate\",\"隔離 (ISO)\":\"Isolate\",\"Aislar\":\"Isolate\",\"Invert\":\"Invert\",\"左右反转\":\"Invert\",\"左右反轉\":\"Invert\",\"Invertir\":\"Invert\",\"Kill\":\"Kill\",\"完全静音\":\"Kill\",\"完全靜音\":\"Kill\",\"Bleed\":\"Bleed\",\"保留直通\":\"Bleed\",\"Fader Echo Beats\":\"Fader Echo Beats\",\"推子回音拍数\":\"Fader Echo Beats\",\"推桿回音拍數\":\"Fader Echo Beats\",\"Beats de Fader Echo\":\"Fader Echo Beats\",\"Fader Echo Feedback\":\"Fader Echo Feedback\",\"推子回音反馈\":\"Fader Echo Feedback\",\"推桿回音回授\":\"Fader Echo Feedback\",\"Realimentación de Fader Echo\":\"Fader Echo Feedback\",\"Default\":\"Default\",\"Predeterminado\":\"Default\",\"Recall\":\"Recall\",\"保持设置\":\"Recall\",\"保留設定\":\"Recall\",\"Recuperar\":\"Recall\",\"Fast\":\"Fast\",\"Rápido\":\"Fast\",\"Mic Attenuation\":\"Mic Attenuation\",\"麦克风衰减\":\"Mic Attenuation\",\"麥克風衰減\":\"Mic Attenuation\",\"Atenuación del mic\":\"Mic Attenuation\",\"Mic 1 Attenuation\":\"Mic 1 Attenuation\",\"麦克风 1 衰减\":\"Mic 1 Attenuation\",\"麥克風 1 衰減\":\"Mic 1 Attenuation\",\"Atenuación del mic 1\":\"Mic 1 Attenuation\",\"Mic 2 Attenuation\":\"Mic 2 Attenuation\",\"麦克风 2 衰减\":\"Mic 2 Attenuation\",\"麥克風 2 衰減\":\"Mic 2 Attenuation\",\"Atenuación del mic 2\":\"Mic 2 Attenuation\",\"Gate Threshold\":\"Gate Threshold\",\"噪声门阈值\":\"Gate Threshold\",\"噪音門閾值\":\"Gate Threshold\",\"Umbral de puerta\":\"Gate Threshold\",\"Mic 1 Gate Threshold\":\"Mic 1 Gate Threshold\",\"麦克风 1 噪声门阈值\":\"Mic 1 Gate Threshold\",\"麥克風 1 噪音門閾值\":\"Mic 1 Gate Threshold\",\"Umbral de puerta del mic 1\":\"Mic 1 Gate Threshold\",\"Mic 2 Gate Threshold\":\"Mic 2 Gate Threshold\",\"麦克风 2 噪声门阈值\":\"Mic 2 Gate Threshold\",\"麥克風 2 噪音門閾值\":\"Mic 2 Gate Threshold\",\"Umbral de puerta del mic 2\":\"Mic 2 Gate Threshold\",\"Talkover Threshold\":\"Talkover Threshold\",\"Talkover 触发阈值\":\"Talkover Threshold\",\"Talkover 觸發閾值\":\"Talkover Threshold\",\"Umbral de Talkover\":\"Talkover Threshold\",\"Mic 1 Talkover Threshold\":\"Mic 1 Talkover Threshold\",\"麦克风 1 Talkover 阈值\":\"Mic 1 Talkover Threshold\",\"麥克風 1 Talkover 閾值\":\"Mic 1 Talkover Threshold\",\"Umbral de Talkover del mic 1\":\"Mic 1 Talkover Threshold\",\"Mic 2 Talkover Threshold\":\"Mic 2 Talkover Threshold\",\"麦克风 2 Talkover 阈值\":\"Mic 2 Talkover Threshold\",\"麥克風 2 Talkover 閾值\":\"Mic 2 Talkover Threshold\",\"Umbral de Talkover del mic 2\":\"Mic 2 Talkover Threshold\",\"Mic 1 EQ\":\"Mic 1 EQ\",\"麦克风 1 均衡器\":\"Mic 1 EQ\",\"麥克風 1 等化器\":\"Mic 1 EQ\",\"EQ del mic 1\":\"Mic 1 EQ\",\"Mic 2 EQ\":\"Mic 2 EQ\",\"麦克风 2 均衡器\":\"Mic 2 EQ\",\"麥克風 2 等化器\":\"Mic 2 EQ\",\"EQ del mic 2\":\"Mic 2 EQ\",\"EQ\":\"EQ\",\"均衡器 (EQ)\":\"EQ\",\"等化器 (EQ)\":\"EQ\",\"Mic Effects\":\"Mic Effects\",\"麦克风效果组\":\"Mic Effects\",\"麥克風效果組\":\"Mic Effects\",\"Efectos de micrófono\":\"Mic Effects\",\"Mic FX\":\"Mic FX\",\"麦克风效果\":\"Mic FX\",\"麥克風效果\":\"Mic FX\",\"FX de micrófono\":\"Mic FX\",\"Mic FX Amount\":\"Mic FX Amount\",\"麦克风效果量\":\"Mic FX Amount\",\"麥克風效果量\":\"Mic FX Amount\",\"Cantidad de FX de micrófono\":\"Mic FX Amount\",\"Mic FX Select\":\"Mic FX Select\",\"麦克风效果选择\":\"Mic FX Select\",\"麥克風效果選擇\":\"Mic FX Select\",\"Selección de FX de micrófono\":\"Mic FX Select\",\"Echo Feedback\":\"Echo Feedback\",\"Echo 反馈\":\"Echo Feedback\",\"Echo 回授\":\"Echo Feedback\",\"Realimentación del eco\":\"Echo Feedback\",\"Echo Speed\":\"Echo Speed\",\"Echo 速度\":\"Echo Speed\",\"Velocidad del eco\":\"Echo Speed\",\"Speakers\":\"Speakers\",\"主音箱\":\"Speakers\",\"主喇叭\":\"Speakers\",\"Altavoces\":\"Speakers\",\"Booth\":\"Booth\",\"监听音箱\":\"Booth\",\"監聽喇叭\":\"Booth\",\"Cabina\":\"Booth\",\"Headphones\":\"Headphones\",\"耳机\":\"Headphones\",\"耳機\":\"Headphones\",\"Auriculares\":\"Headphones\",\"Zone\":\"Zone\",\"副区\":\"Zone\",\"副區\":\"Zone\",\"Zona\":\"Zone\",\"Thru\":\"Thru\",\"直通\":\"Thru\",\"Left\":\"Left\",\"左\":\"Left\",\"Izquierda\":\"Left\",\"Right\":\"Right\",\"右\":\"Right\",\"Derecha\":\"Right\",\"Pre-Fader\":\"Pre-Fader\",\"推子前\":\"Pre-Fader\",\"推桿前\":\"Pre-Fader\",\"Pre-fader\":\"Pre-Fader\",\"Post-Fader\":\"Post-Fader\",\"推子后\":\"Post-Fader\",\"推桿後\":\"Post-Fader\",\"Post-fader\":\"Post-Fader\",\"Ableton Link Offset\":\"Ableton Link Offset\",\"Ableton Link 延迟补偿\":\"Ableton Link Offset\",\"Ableton Link 延遲補償\":\"Ableton Link Offset\",\"Desfase de Ableton Link\":\"Ableton Link Offset\",\"Connected\":\"Connected\",\"已连接\":\"Connected\",\"已連線\":\"Connected\",\"Conectado\":\"Connected\",\"Not Connected\":\"Not Connected\",\"未连接\":\"Not Connected\",\"未連線\":\"Not Connected\",\"No conectado\":\"Not Connected\",\"No Internet Connection\":\"No Internet Connection\",\"无互联网连接\":\"No internet connection\",\"無網際網路連線\":\"No internet connection\",\"Sin conexión a internet\":\"No internet connection\",\"No internet connection\":\"No internet connection\",\"Strength\":\"Strength\",\"信号强度\":\"Strength\",\"訊號強度\":\"Strength\",\"Intensidad\":\"Strength\",\"IP Version 4 Address\":\"IP Version 4 Address\",\"IPv4 地址\":\"IP Version 4 Address\",\"IPv4 位址\":\"IP Version 4 Address\",\"Dirección IPv4\":\"IP Version 4 Address\",\"Login Credentials\":\"Login Credentials\",\"登录凭据\":\"Login Credentials\",\"登入憑證\":\"Login Credentials\",\"Credenciales de inicio de sesión\":\"Login Credentials\",\"Forget\":\"Forget\",\"忘记\":\"Forget\",\"忘記\":\"Forget\",\"Olvidar\":\"Forget\",\"Preferred Networks\":\"Preferred Networks\",\"首选网络\":\"Preferred Networks\",\"慣用網路\":\"Preferred Networks\",\"Redes preferidas\":\"Preferred Networks\",\"Available Networks\":\"Available Networks\",\"可用网络\":\"Available Networks\",\"可用網路\":\"Available Networks\",\"Redes disponibles\":\"Available Networks\",\"Searching for wireless networks\":\"Searching for wireless networks\",\"正在搜索无线网络\":\"Searching for wireless networks\",\"正在搜尋無線網路\":\"Searching for wireless networks\",\"Buscando redes inalámbricas\":\"Searching for wireless networks\",\"Wi-Fi is currently disabled.<br />To see available networks, first enable Wi-Fi.\":\"Wi-Fi is currently disabled.<br />To see available networks, first enable Wi-Fi.\",\"Wi-Fi 当前已关闭。<br />请先开启 Wi-Fi 以查看可用网络。\":\"Wi-Fi is currently disabled.<br />To see available networks, first enable Wi-Fi.\",\"Wi-Fi 目前已關閉。<br />請先開啟 Wi-Fi 以查看可用網路。\":\"Wi-Fi is currently disabled.<br />To see available networks, first enable Wi-Fi.\",\"El Wi-Fi está desactivado.<br />Para ver las redes disponibles, activa primero el Wi-Fi.\":\"Wi-Fi is currently disabled.<br />To see available networks, first enable Wi-Fi.\",\"Ensure you are connected to Wi-Fi to receive the latest updates and features\":\"Ensure you are connected to Wi-Fi to receive the latest updates and features\",\"请连接 Wi-Fi 以获取最新更新与功能\":\"Ensure you are connected to Wi-Fi to receive the latest updates and features\",\"請連線至 Wi-Fi 以取得最新更新與功能\":\"Ensure you are connected to Wi-Fi to receive the latest updates and features\",\"Conéctate al Wi-Fi para recibir las últimas actualizaciones y funciones\":\"Ensure you are connected to Wi-Fi to receive the latest updates and features\",\"Failed to connect to Wi-Fi network.\":\"Failed to connect to Wi-Fi network.\",\"连接 Wi-Fi 网络失败。\":\"Failed to connect to Wi-Fi network.\",\"連線至 Wi-Fi 網路失敗。\":\"Failed to connect to Wi-Fi network.\",\"No se pudo conectar a la red Wi-Fi.\":\"Failed to connect to Wi-Fi network.\",\"Password was not accepted.\":\"Password was not accepted.\",\"密码不正确。\":\"Password was not accepted.\",\"密碼不正確。\":\"Password was not accepted.\",\"La contraseña no es correcta.\":\"Password was not accepted.\",\"Lost connection to Wi-Fi network.\":\"Lost connection to Wi-Fi network.\",\"Wi-Fi 网络连接已断开。\":\"Lost connection to Wi-Fi network.\",\"Wi-Fi 網路連線已中斷。\":\"Lost connection to Wi-Fi network.\",\"Se ha perdido la conexión con la red Wi-Fi.\":\"Lost connection to Wi-Fi network.\",\"Paired Player\":\"Paired Player\",\"双碟机配对\":\"Paired Player\",\"雙碟機配對\":\"Paired Player\",\"Reproductor emparejado\":\"Paired Player\",\"Paired Player: this player's active layer and the other player's active deck, one lane each\":\"Paired Player: this player's active layer and the other player's active deck, one lane each\",\"双碟机配对：本机当前 Layer 与另一台碟机的当前轨各占一条波形\":\"Paired Player: this player's active layer and the other player's active deck, one lane each\",\"雙碟機配對：本機目前 Layer 與另一台碟機的目前軌各佔一條波形\":\"Paired Player: this player's active layer and the other player's active deck, one lane each\",\"Reproductor emparejado: la capa activa de este reproductor y el deck activo del otro, una franja cada uno\":\"Paired Player: this player's active layer and the other player's active deck, one lane each\",\"Paired Player needs 4-Deck Role Auto, 1+3, 2+4, 1 or 2\":\"Paired Player needs 4-Deck Role Auto, 1+3, 2+4, 1 or 2\",\"双碟机配对需要四轨角色为自动、1+3、2+4、1 或 2\":\"Paired Player needs 4-Deck Role Auto, 1+3, 2+4, 1 or 2\",\"雙碟機配對需要四軌角色為自動、1+3、2+4、1 或 2\":\"Paired Player needs 4-Deck Role Auto, 1+3, 2+4, 1 or 2\",\"Reproductor emparejado necesita Rol de 4 decks en Automático, 1+3, 2+4, 1 o 2\":\"Paired Player needs 4-Deck Role Auto, 1+3, 2+4, 1 or 2\",\"No paired player\":\"No paired player\",\"未连接配对碟机\":\"No paired player\",\"未連接配對碟機\":\"No paired player\",\"Sin reproductor emparejado\":\"No paired player\",\"Linked View\":\"Linked View\",\"联机视图\":\"Linked View\",\"聯機視圖\":\"Linked View\",\"Vista vinculada\":\"Linked View\",\"Single / Dual layer: Shift + Layer, or Layout > PERFORMANCE LAYOUT > Deck Layout\":\"Single / Dual layer: Shift + Layer, or Layout > PERFORMANCE LAYOUT > Deck Layout\",\"单层 / 双层：Shift + Layer，或 布局 > 演出布局 > 碟机排列\":\"Single / Dual layer: Shift + Layer, or Layout > PERFORMANCE LAYOUT > Deck Layout\",\"單層 / 雙層：Shift + Layer，或 版面 > 演出配置 > 碟機排列\":\"Single / Dual layer: Shift + Layer, or Layout > PERFORMANCE LAYOUT > Deck Layout\",\"Simple / Doble: Shift + Layer, o Disposición > DISPOSICIÓN DE ACTUACIÓN > Disposición de decks\":\"Single / Dual layer: Shift + Layer, or Layout > PERFORMANCE LAYOUT > Deck Layout\",\"Stock\":\"Stock\",\"原厂\":\"Stock\",\"原廠\":\"Stock\",\"Original\":\"Stock\",\"Preparing USB…\":\"Preparing USB…\",\"正在准备 USB…\":\"Preparing USB…\",\"正在準備 USB…\":\"Preparing USB…\",\"Preparando el USB…\":\"Preparing USB…\",\"Loading USB…\":\"Loading USB…\",\"U盘载入中…\":\"Loading USB…\",\"隨身碟載入中…\":\"Loading USB…\",\"Cargando USB…\":\"Loading USB…\",\"Loading SD card…\":\"Loading SD card…\",\"SD 卡载入中…\":\"Loading SD card…\",\"SD 卡載入中…\":\"Loading SD card…\",\"Cargando tarjeta SD…\":\"Loading SD card…\",\"Importing rekordbox library…\":\"Importing rekordbox library…\",\"正在导入 rekordbox 曲库…\":\"Importing rekordbox library…\",\"正在匯入 rekordbox 曲庫…\":\"Importing rekordbox library…\",\"Importando la biblioteca de rekordbox…\":\"Importing rekordbox library…\",\"Opening rekordbox library…\":\"Opening rekordbox library…\",\"正在打开 rekordbox 曲库…\":\"Opening rekordbox library…\",\"正在開啟 rekordbox 曲庫…\":\"Opening rekordbox library…\",\"Abriendo la biblioteca de rekordbox…\":\"Opening rekordbox library…\",\"Waiting for other decks to finish…\":\"Waiting for other decks to finish…\",\"正在等待其他碟机完成…\":\"Waiting for other decks to finish…\",\"正在等待其他播放機完成…\":\"Waiting for other decks to finish…\",\"Esperando a que terminen los otros decks…\":\"Waiting for other decks to finish…\",\"USB conversion timed out\":\"USB conversion timed out\",\"U盘载入超时\":\"USB conversion timed out\",\"隨身碟載入逾時\":\"USB conversion timed out\",\"Tiempo de espera de carga USB agotado\":\"USB conversion timed out\",\"USB conversion failed\":\"USB conversion failed\",\"U盘载入失败\":\"USB conversion failed\",\"隨身碟載入失敗\":\"USB conversion failed\",\"Error al cargar el USB\":\"USB conversion failed\",\"SD card conversion timed out\":\"SD card conversion timed out\",\"SD 卡载入超时\":\"SD card conversion timed out\",\"SD 卡載入逾時\":\"SD card conversion timed out\",\"Tiempo de espera de carga de tarjeta SD agotado\":\"SD card conversion timed out\",\"SD card conversion failed\":\"SD card conversion failed\",\"SD 卡载入失败\":\"SD card conversion failed\",\"SD 卡載入失敗\":\"SD card conversion failed\",\"Error al cargar la tarjeta SD\":\"SD card conversion failed\",\"Output Source\":\"Output Source\",\"输出来源\":\"Output Source\",\"輸出來源\":\"Output Source\",\"Fuente de salida\":\"Output Source\",\"Settings copy\":\"Settings copy\",\"复制设置\":\"Copy settings\",\"複製設定\":\"Copy settings\",\"Copia de ajustes\":\"Settings copy\",\"Copy settings from another deck\":\"Copy settings from another deck\",\"从另一台设备复制设置\":\"Copy settings from another deck\",\"從另一台裝置複製設定\":\"Copy settings from another deck\",\"Copiar ajustes de otro deck\":\"Copy settings from another deck\",\"Select a deck\":\"Select a deck\",\"选择设备\":\"Select a deck\",\"選擇裝置\":\"Select a deck\",\"Selecciona un deck\":\"Select a deck\",\"Copy settings\":\"Copy settings\",\"Copiar ajustes\":\"Copy settings\",\"Undo last copy\":\"Undo last copy\",\"撤销上次复制\":\"Undo last copy\",\"復原上次複製\":\"Undo last copy\",\"Deshacer última copia\":\"Undo last copy\",\"Stock preferences\":\"Stock preferences\",\"原厂偏好设置\":\"Stock preferences\",\"原廠偏好設定\":\"Stock preferences\",\"Preferencias de fábrica\":\"Stock preferences\",\"EngineX settings\":\"EngineX settings\",\"EngineX 设置\":\"EngineX settings\",\"EngineX 設定\":\"EngineX settings\",\"Ajustes de EngineX\":\"EngineX settings\",\"Skipped settings\":\"Skipped settings\",\"已跳过的设置\":\"Skipped settings\",\"已略過的設定\":\"Skipped settings\",\"Ajustes omitidos\":\"Skipped settings\",\"Engine will restart and playback will stop.\":\"Engine will restart and playback will stop.\",\"Engine 将重启，播放会停止。\":\"Engine will restart and playback will stop.\",\"Engine 將重新啟動，播放會停止。\":\"Engine will restart and playback will stop.\",\"Engine se reiniciará y la reproducción se detendrá.\":\"Engine will restart and playback will stop.\",\"Player number, role, colours and identity stay on this deck.\":\"Player number, role, colours and identity stay on this deck.\",\"保留本机的碟机编号、角色、颜色和身份信息。\":\"Player number, role, colours and identity stay on this deck.\",\"保留本機的碟機編號、角色、顏色與身分資訊。\":\"Player number, role, colours and identity stay on this deck.\",\"El número de reproductor, rol, colores e identidad se mantienen en este deck.\":\"Player number, role, colours and identity stay on this deck.\",\"Allow settings copy?\":\"Allow settings copy?\",\"允许复制设置？\":\"Allow settings copy?\",\"允許複製設定？\":\"Allow settings copy?\",\"¿Permitir copia de ajustes?\":\"Allow settings copy?\",\"Allow this deck to read your preferences once?\":\"Allow this deck to read your preferences once?\",\"允许这台设备读取一次偏好设置？\":\"Allow this deck to read your preferences once?\",\"允許這台裝置讀取一次偏好設定？\":\"Allow this deck to read your preferences once?\",\"¿Permitir que este deck lea tus preferencias una vez?\":\"Allow this deck to read your preferences once?\",\"Approve the request on the source deck\":\"Approve the request on the source deck\",\"请在来源设备上允许此次请求\":\"Approve the request on the source deck\",\"請在來源裝置上允許此次要求\":\"Approve the request on the source deck\",\"Aprueba la solicitud en el deck de origen\":\"Approve the request on the source deck\",\"Pause playback before copying or undoing settings\":\"Pause playback before copying or undoing settings\",\"请先暂停播放，再复制或撤销设置\":\"pause playback before copying or undoing settings\",\"請先暫停播放，再複製或復原設定\":\"pause playback before copying or undoing settings\",\"Pausa la reproducción antes de copiar o deshacer ajustes\":\"Pause playback before copying or undoing settings\",\"Include EngineX settings\":\"Include EngineX settings\",\"包含 EngineX 设置\":\"Include EngineX settings\",\"包含 EngineX 設定\":\"Include EngineX settings\",\"Incluir ajustes de EngineX\":\"Include EngineX settings\",\"Previous settings restored\":\"Previous settings restored\",\"已恢复之前的设置\":\"Previous settings restored\",\"已還原先前的設定\":\"Previous settings restored\",\"Ajustes anteriores restaurados\":\"Previous settings restored\",\"Settings copied\":\"Settings copied\",\"设置已复制\":\"Settings copied\",\"設定已複製\":\"Settings copied\",\"Ajustes copiados\":\"Settings copied\",\"Settings request failed\":\"Settings request failed\",\"设置请求失败\":\"Settings request failed\",\"設定要求失敗\":\"Settings request failed\",\"Error en la solicitud de ajustes\":\"Settings request failed\",\"Settings request timed out\":\"Settings request timed out\",\"设置请求超时\":\"Settings request timed out\",\"設定要求逾時\":\"Settings request timed out\",\"Tiempo de espera agotado para la solicitud de ajustes\":\"Settings request timed out\",\"Engine did not finish loading the profile\":\"Engine did not finish loading the profile\",\"Engine 未能完成加载设置\":\"Engine did not finish loading the profile\",\"Engine 未能完成載入設定\":\"Engine did not finish loading the profile\",\"Engine no terminó de cargar el perfil\":\"Engine did not finish loading the profile\",\"native preferences are not ready\":\"native preferences are not ready\",\"原厂偏好设置尚未就绪\":\"native preferences are not ready\",\"原廠偏好設定尚未就緒\":\"native preferences are not ready\",\"las preferencias de fábrica no están listas\":\"native preferences are not ready\",\"source is not a discovered EngineX peer\":\"source is not a discovered EngineX peer\",\"来源设备已离线，请重新选择\":\"source is not a discovered EngineX peer\",\"來源裝置已離線，請重新選擇\":\"source is not a discovered EngineX peer\",\"el origen no es un par EngineX detectado\":\"source is not a discovered EngineX peer\",\"could not reach source deck\":\"could not reach source deck\",\"无法连接来源设备\":\"could not reach source deck\",\"無法連線至來源裝置\":\"could not reach source deck\",\"no se pudo conectar con el deck de origen\":\"could not reach source deck\",\"source deck cannot accept this request\":\"source deck cannot accept this request\",\"来源设备暂时无法接受请求\":\"source deck cannot accept this request\",\"來源裝置暫時無法接受要求\":\"source deck cannot accept this request\",\"el deck de origen no puede aceptar esta solicitud\":\"source deck cannot accept this request\",\"settings request expired\":\"settings request expired\",\"复制设置请求已过期\":\"settings request expired\",\"複製設定要求已過期\":\"settings request expired\",\"la solicitud de ajustes ha caducado\":\"settings request expired\",\"source screen authentication required\":\"source screen authentication required\",\"来源设备验证未完成，请重试\":\"source screen authentication required\",\"來源裝置驗證未完成，請重試\":\"source screen authentication required\",\"se requiere autenticación en la pantalla de origen\":\"source screen authentication required\",\"no settings copy to undo\":\"no settings copy to undo\",\"没有可撤销的设置复制\":\"no settings copy to undo\",\"沒有可復原的設定複製\":\"no settings copy to undo\",\"no hay copia de ajustes para deshacer\":\"no settings copy to undo\",\"pause playback before copying or undoing settings\":\"pause playback before copying or undoing settings\",\"pausa la reproducción antes de copiar o deshacer ajustes\":\"pause playback before copying or undoing settings\",\"Engine did not accept every preference; restore the previous settings\":\"Engine did not accept every preference; restore the previous settings\",\"Engine 未接受全部设置，请恢复之前的设置\":\"Engine did not accept every preference; restore the previous settings\",\"Engine 未接受全部設定，請還原先前的設定\":\"Engine did not accept every preference; restore the previous settings\",\"Engine no aceptó todas las preferencias; restaura los ajustes anteriores\":\"Engine did not accept every preference; restore the previous settings\",\"settings import failed; undo restores the previous settings\":\"settings import failed; undo restores the previous settings\",\"设置导入失败，可撤销以恢复之前的设置\":\"settings import failed; undo restores the previous settings\",\"設定匯入失敗，可復原以還原先前的設定\":\"settings import failed; undo restores the previous settings\",\"error al importar ajustes; deshacer restaura los ajustes anteriores\":\"settings import failed; undo restores the previous settings\",\"select a local USB or SD drive\":\"select a local USB or SD drive\",\"请选择本机 USB 或 SD 存储设备\":\"select a local USB or SD drive\",\"請選擇本機 USB 或 SD 儲存裝置\":\"select a local USB or SD drive\",\"selecciona una unidad local USB o SD\":\"select a local USB or SD drive\",\"could not read the native drive profile\":\"could not read the native drive profile\",\"无法读取存储设备上的原厂设置\":\"could not read the native drive profile\",\"無法讀取儲存裝置上的原廠設定\":\"could not read the native drive profile\",\"no se pudo leer el perfil de la unidad nativa\":\"could not read the native drive profile\",\"EngineX profile is missing, invalid or belongs to a different native profile\":\"EngineX profile is missing, invalid or belongs to a different native profile\",\"EngineX 设置文件缺失、无效或与原厂设置不匹配\":\"EngineX profile is missing, invalid or belongs to a different native profile\",\"EngineX 設定檔遺失、無效或與原廠設定不符\":\"EngineX profile is missing, invalid or belongs to a different native profile\",\"el perfil de EngineX falta, no es válido o pertenece a otro perfil nativo\":\"EngineX profile is missing, invalid or belongs to a different native profile\",\"drive profile changed; review and confirm it again\":\"drive profile changed; review and confirm it again\",\"存储设备上的设置已更改，请重新确认\":\"drive profile changed; review and confirm it again\",\"儲存裝置上的設定已變更，請重新確認\":\"drive profile changed; review and confirm it again\",\"el perfil de la unidad ha cambiado; revísalo y confírmalo de nuevo\":\"drive profile changed; review and confirm it again\",\"No Track Loaded\":\"No Track Loaded\",\"未加载曲目\":\"No Track Loaded\",\"未載入曲目\":\"No Track Loaded\",\"No hay pista cargada\":\"No Track Loaded\",\"Crossfader Calibration\":\"Crossfader Calibration\",\"交叉推子校准\":\"Crossfader Calibration\",\"交叉推桿校準\":\"Crossfader Calibration\",\"Calibración del crossfader\":\"Crossfader Calibration\",\"Slowly and smoothly move the fader from right to left twice. Avoid applying excessive force at either endpoint.\":\"Slowly and smoothly move the fader from right to left twice. Avoid applying excessive force at either endpoint.\",\"将推子从右向左缓慢平稳地推动两次，两端不要过度用力。\":\"Slowly and smoothly move the fader from right to left twice. Avoid applying excessive force at either endpoint.\",\"將推桿從右向左緩慢平穩地推動兩次，兩端不要過度用力。\":\"Slowly and smoothly move the fader from right to left twice. Avoid applying excessive force at either endpoint.\",\"Mueve el fader despacio y con suavidad de derecha a izquierda dos veces. No hagas demasiada fuerza en los extremos.\":\"Slowly and smoothly move the fader from right to left twice. Avoid applying excessive force at either endpoint.\",\"Log Out\":\"Log Out\",\"Cerrar sesión\":\"Log Out\",\"Account in use\":\"Account in use\",\"账号正在使用中\":\"Account in use\",\"帳號使用中\":\"Account in use\",\"Cuenta en uso\":\"Account in use\",\"Are you sure you want to discard the recording?\":\"Are you sure you want to discard the recording?\",\"确定要丢弃这段录音吗？\":\"Are you sure you want to discard the recording?\",\"確定要捨棄這段錄音嗎？\":\"Are you sure you want to discard the recording?\",\"¿Seguro que quieres descartar la grabación?\":\"Are you sure you want to discard the recording?\",\"Artist\":\"Artist\",\"艺人\":\"Artist\",\"藝人\":\"Artist\",\"Artista\":\"Artist\",\"Authorized\":\"Authorized\",\"已授权\":\"Authorized\",\"已授權\":\"Authorized\",\"Autorizado\":\"Authorized\",\"Authorized For Offline Streaming\":\"Authorized For Offline Streaming\",\"已授权离线流媒体\":\"Authorized For Offline Streaming\",\"已授權離線串流\":\"Authorized For Offline Streaming\",\"Autorizado para streaming sin conexión\":\"Authorized For Offline Streaming\",\"CONNECTION LOST. Reconnect to continue playing playlist.\":\"CONNECTION LOST. Reconnect to continue playing playlist.\",\"连接已断开。重新连接后可继续播放歌单。\":\"CONNECTION LOST. Reconnect to continue playing playlist.\",\"連線已中斷。重新連線後可繼續播放歌單。\":\"CONNECTION LOST. Reconnect to continue playing playlist.\",\"CONEXIÓN PERDIDA. Vuelve a conectar para seguir reproduciendo la lista.\":\"CONNECTION LOST. Reconnect to continue playing playlist.\",\"CONT.\":\"CONT.\",\"续播\":\"CONT.\",\"續播\":\"CONT.\",\"Checking for update\":\"Checking for update\",\"正在检查更新\":\"Checking for update\",\"正在檢查更新\":\"Checking for update\",\"Buscando actualizaciones\":\"Checking for update\",\"Choose your Database\":\"Choose your Database\",\"选择数据库\":\"Choose your Database\",\"選擇資料庫\":\"Choose your Database\",\"Elige tu base de datos\":\"Choose your Database\",\"Connect your Engine profile to your hardware.\":\"Connect your Engine profile to your hardware.\",\"将你的 Engine 账号与设备绑定。\":\"Connect your Engine profile to your hardware.\",\"將你的 Engine 帳號與裝置綁定。\":\"Connect your Engine profile to your hardware.\",\"Conecta tu perfil de Engine a tu equipo.\":\"Connect your Engine profile to your hardware.\",\"Current Dropbox database will not be available during the download process.\":\"Current Dropbox database will not be available during the download process.\",\"下载期间当前的 Dropbox 数据库将不可用。\":\"Current Dropbox database will not be available during the download process.\",\"下載期間目前的 Dropbox 資料庫將無法使用。\":\"Current Dropbox database will not be available during the download process.\",\"La base de datos actual de Dropbox no estará disponible durante la descarga.\":\"Current Dropbox database will not be available during the download process.\",\"Delete Anchor\":\"Delete Anchor\",\"删除锚点\":\"Delete Anchor\",\"刪除錨點\":\"Delete Anchor\",\"Borrar ancla\":\"Delete Anchor\",\"Delete local content\":\"Delete local content\",\"删除本地内容\":\"Delete local content\",\"刪除本機內容\":\"Delete local content\",\"Borrar contenido local\":\"Delete local content\",\"Destination\":\"Destination\",\"目标位置\":\"Destination\",\"目標位置\":\"Destination\",\"Destino\":\"Destination\",\"Device Became Inactive\":\"Device Became Inactive\",\"设备已变为非活动状态\":\"Device Became Inactive\",\"裝置已變為非使用中\":\"Device Became Inactive\",\"Dispositivo inactivo\":\"Device Became Inactive\",\"Device Type\":\"Device Type\",\"设备类型\":\"Device Type\",\"裝置類型\":\"Device Type\",\"Tipo de dispositivo\":\"Device Type\",\"Downbeat Left\":\"Downbeat Left\",\"强拍左移\":\"Downbeat Left\",\"強拍左移\":\"Downbeat Left\",\"Downbeat a la izquierda\":\"Downbeat Left\",\"Downbeat Right\":\"Downbeat Right\",\"强拍右移\":\"Downbeat Right\",\"強拍右移\":\"Downbeat Right\",\"Downbeat a la derecha\":\"Downbeat Right\",\"Download completed\":\"Download completed\",\"下载完成\":\"Download completed\",\"下載完成\":\"Download completed\",\"Descarga completada\":\"Download completed\",\"Engine DJ Profiles\":\"Engine DJ Profiles\",\"Engine DJ 账号\":\"Engine DJ Profiles\",\"Engine DJ 帳號\":\"Engine DJ Profiles\",\"Perfiles de Engine DJ\":\"Engine DJ Profiles\",\"Engine Library unsupported\":\"Engine Library unsupported\",\"不支持此 Engine 曲库\":\"Engine Library unsupported\",\"不支援此 Engine 曲庫\":\"Engine Library unsupported\",\"Biblioteca no compatible\":\"Engine Library unsupported\",\"Enter the password for '\":\"Enter the password for '\",\"输入密码：'\":\"Enter the password for '\",\"輸入密碼：'\":\"Enter the password for '\",\"Introduce la contraseña de '\":\"Enter the password for '\",\"Fader FX\":\"Fader FX\",\"推子效果\":\"Fader FX\",\"推桿效果\":\"Fader FX\",\"FX de fader\":\"Fader FX\",\"Firmware version mismatch\":\"Firmware version mismatch\",\"固件版本不一致\":\"Firmware version mismatch\",\"韌體版本不一致\":\"Firmware version mismatch\",\"Versiones de firmware distintas\":\"Firmware version mismatch\",\"Follow Lead Deck\":\"Follow Lead Deck\",\"跟随主导碟机\":\"Follow Lead Deck\",\"跟隨主導碟機\":\"Follow Lead Deck\",\"Seguir al deck líder\":\"Follow Lead Deck\",\"Incompatible Format\":\"Incompatible Format\",\"格式不兼容\":\"Incompatible Format\",\"格式不相容\":\"Incompatible Format\",\"Formato incompatible\":\"Incompatible Format\",\"Insert Anchor\":\"Insert Anchor\",\"插入锚点\":\"Insert Anchor\",\"插入錨點\":\"Insert Anchor\",\"Insertar ancla\":\"Insert Anchor\",\"LIBRARY\":\"LIBRARY\",\"BIBLIOTECA\":\"LIBRARY\",\"Loading to Sampler\":\"Loading to Sampler\",\"正在加载到采样器\":\"Loading to Sampler\",\"正在載入取樣器\":\"Loading to Sampler\",\"Cargando en el sampler\":\"Loading to Sampler\",\"Loading..\":\"Loading..\",\"加载中…\":\"Loading..\",\"載入中…\":\"Loading..\",\"Local Drive\":\"Local Drive\",\"本地磁盘\":\"Local Drive\",\"本機磁碟\":\"Local Drive\",\"Unidad local\":\"Local Drive\",\"Lock\":\"Lock\",\"Bloquear\":\"Lock\",\"Locked\":\"Locked\",\"已锁定\":\"Locked\",\"已鎖定\":\"Locked\",\"Bloqueado\":\"Locked\",\"Login & Device Registration Successful\":\"Login & Device Registration Successful\",\"登录并注册设备成功\":\"Login & Device Registration Successful\",\"登入並註冊裝置成功\":\"Login & Device Registration Successful\",\"Inicio de sesión y registro del dispositivo correctos\":\"Login & Device Registration Successful\",\"Login Successful\":\"Login Successful\",\"登录成功\":\"Login Successful\",\"登入成功\":\"Login Successful\",\"Inicio de sesión correcto\":\"Login Successful\",\"Match Rules\":\"Match Rules\",\"Match 规则\":\"Match Rules\",\"Match 規則\":\"Match Rules\",\"Reglas de Match\":\"Match Rules\",\"Maximizing Recording Volume\":\"Maximizing Recording Volume\",\"正在优化录音音量\":\"Maximizing Recording Volume\",\"正在最佳化錄音音量\":\"Maximizing Recording Volume\",\"Maximizando el volumen de grabación\":\"Maximizing Recording Volume\",\"Media not ejected properly. This can corrupt the database. Eject before removing.\":\"Media not ejected properly. This can corrupt the database. Eject before removing.\",\"存储设备未正确弹出，可能损坏数据库。请先弹出再拔出。\":\"Media not ejected properly. This can corrupt the database. Eject before removing.\",\"儲存裝置未正確退出，可能損壞資料庫。請先退出再拔除。\":\"Media not ejected properly. This can corrupt the database. Eject before removing.\",\"El soporte no se expulsó correctamente. Esto puede dañar la base de datos. Expúlsalo antes de retirarlo.\":\"Media not ejected properly. This can corrupt the database. Eject before removing.\",\"New UI\":\"New UI\",\"新界面\":\"New UI\",\"新介面\":\"New UI\",\"Nueva interfaz\":\"New UI\",\"No Accounts Found\":\"No Accounts Found\",\"未找到账号\":\"No Accounts Found\",\"找不到帳號\":\"No Accounts Found\",\"No se encontraron cuentas\":\"No Accounts Found\",\"No Update Available\":\"No Update Available\",\"No hay actualizaciones\":\"No Update Available\",\"No source drive available\":\"No source drive available\",\"没有可用的来源盘\":\"No source drive available\",\"沒有可用的來源磁碟\":\"No source drive available\",\"No hay unidad de origen\":\"No source drive available\",\"Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.\":\"Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.\",\"节拍网格、Cue、Loop 和波形数据不会被保存，也不会显示已播放状态。要启用这些功能，请连接兼容的存储设备。\":\"Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.\",\"節拍網格、Cue、Loop 和波形資料不會被儲存，也不會顯示已播放狀態。要啟用這些功能，請連接相容的儲存裝置。\":\"Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.\",\"Los datos de beatgrid, cue, loop y forma de onda no se guardarán y no se mostrará el estado de reproducido. Para activar estas funciones, conecta una unidad compatible.\":\"Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.\",\"Note: Existing streaming/cloud logins will be removed and tracks loaded to deck will be ejected.\":\"Note: Existing streaming/cloud logins will be removed and tracks loaded to deck will be ejected.\",\"注意：现有的流媒体/云端登录将被移除，已加载到碟机的曲目将被退出。\":\"Note: Existing streaming/cloud logins will be removed and tracks loaded to deck will be ejected.\",\"注意：現有的串流/雲端登入將被移除，已載入碟機的曲目將被退出。\":\"Note: Existing streaming/cloud logins will be removed and tracks loaded to deck will be ejected.\",\"Nota: se eliminarán los inicios de sesión de streaming/nube y se expulsarán las pistas cargadas en los decks.\":\"Note: Existing streaming/cloud logins will be removed and tracks loaded to deck will be ejected.\",\"OK\":\"OK\",\"Offline Device Limit Reached\":\"Offline Device Limit Reached\",\"已达到离线设备上限\":\"Offline Device Limit Reached\",\"已達離線裝置上限\":\"Offline Device Limit Reached\",\"Límite offline alcanzado\":\"Offline Device Limit Reached\",\"Offline Library Management\":\"Offline Library Management\",\"离线曲库管理\":\"Offline Library Management\",\"離線曲庫管理\":\"Offline Library Management\",\"Gestión de la biblioteca sin conexión\":\"Offline Library Management\",\"Offline Track Total\":\"Offline Track Total\",\"离线曲目总数\":\"Offline Track Total\",\"離線曲目總數\":\"Offline Track Total\",\"Total de pistas sin conexión\":\"Offline Track Total\",\"Or visit\":\"Or visit\",\"或访问\":\"Or visit\",\"或造訪\":\"Or visit\",\"O visita\":\"Or visit\",\"Or visit \":\"Or visit \",\"或访问 \":\"Or visit \",\"或造訪 \":\"Or visit \",\"O visita \":\"Or visit \",\"PLAYER\":\"PLAYER\",\"REPRODUCTOR\":\"PLAYER\",\"PLAYER %1\":\"PLAYER %1\",\"碟机 %1\":\"PLAYER %1\",\"碟機 %1\":\"PLAYER %1\",\"REPRODUCTOR %1\":\"PLAYER %1\",\"POWER LOSS\":\"POWER LOSS\",\"断电\":\"POWER LOSS\",\"斷電\":\"POWER LOSS\",\"CORTE DE CORRIENTE\":\"POWER LOSS\",\"Pause playback to enable\":\"Pause playback to enable\",\"暂停播放后可用\":\"Pause playback to enable\",\"暫停播放後可用\":\"Pause playback to enable\",\"Pausa la reproducción para activarlo\":\"Pause playback to enable\",\"Playback was stopped due to 5 consecutive errors. Please check your connection.\":\"Playback was stopped due to 5 consecutive errors. Please check your connection.\",\"连续 5 次出错，播放已停止。请检查网络连接。\":\"Playback was stopped due to 5 consecutive errors. Please check your connection.\",\"連續 5 次出錯，播放已停止。請檢查網路連線。\":\"Playback was stopped due to 5 consecutive errors. Please check your connection.\",\"La reproducción se detuvo tras 5 errores seguidos. Comprueba tu conexión.\":\"Playback was stopped due to 5 consecutive errors. Please check your connection.\",\"Players must be set to the same streaming quality to instant double.\":\"Players must be set to the same streaming quality to instant double.\",\"碟机需设为相同的流媒体音质才能 Instant Double。\":\"Players must be set to the same streaming quality to instant double.\",\"碟機需設為相同的串流音質才能 Instant Double。\":\"Players must be set to the same streaming quality to instant double.\",\"Los reproductores deben tener la misma calidad de streaming para usar Instant Double.\":\"Players must be set to the same streaming quality to instant double.\",\"Playlist Bank could not be assigned.\":\"Playlist Bank could not be assigned.\",\"无法分配 Playlist Bank。\":\"Playlist Bank could not be assigned.\",\"無法指派 Playlist Bank。\":\"Playlist Bank could not be assigned.\",\"No se pudo asignar el Playlist Bank.\":\"Playlist Bank could not be assigned.\",\"Playlist deck cannot be enabled as recording is in process.\":\"Playlist deck cannot be enabled as recording is in process.\",\"正在录音，无法启用歌单碟机。\":\"Playlist deck cannot be enabled as recording is in process.\",\"正在錄音，無法啟用歌單碟機。\":\"Playlist deck cannot be enabled as recording is in process.\",\"El Playlist Deck no se puede activar mientras se está grabando.\":\"Playlist deck cannot be enabled as recording is in process.\",\"Please ensure your internal drive has been formatted to exFAT\":\"Please ensure your internal drive has been formatted to exFAT\",\"请确认内置硬盘已格式化为 exFAT\":\"Please ensure your internal drive has been formatted to exFAT\",\"請確認內建硬碟已格式化為 exFAT\":\"Please ensure your internal drive has been formatted to exFAT\",\"Asegúrate de que la unidad interna esté formateada en exFAT\":\"Please ensure your internal drive has been formatted to exFAT\",\"Please reboot to activate.\":\"Please reboot to activate.\",\"请重启以启用。\":\"Please reboot to activate.\",\"請重新啟動以啟用。\":\"Please reboot to activate.\",\"Reinicia para activarlo.\":\"Please reboot to activate.\",\"Please shutdown device\":\"Please shutdown device\",\"请关闭设备\":\"Please shutdown device\",\"請關閉裝置\":\"Please shutdown device\",\"Apaga el dispositivo\":\"Please shutdown device\",\"Recording error\":\"Recording error\",\"录音出错\":\"Recording error\",\"錄音錯誤\":\"Recording error\",\"Error de grabación\":\"Recording error\",\"Release\":\"Release\",\"发行\":\"Release\",\"發行\":\"Release\",\"Lanzamiento\":\"Release\",\"Remove All Tracks\":\"Remove All Tracks\",\"移除全部曲目\":\"Remove All Tracks\",\"Quitar todas las pistas\":\"Remove All Tracks\",\"Remove Offline Tracks\":\"Remove Offline Tracks\",\"移除离线曲目\":\"Remove Offline Tracks\",\"移除離線曲目\":\"Remove Offline Tracks\",\"Quitar pistas sin conexión\":\"Remove Offline Tracks\",\"Retry\":\"Retry\",\"重试\":\"Retry\",\"重試\":\"Retry\",\"Reintentar\":\"Retry\",\"SAVE TO MY DRIVE\":\"SAVE TO MY DRIVE\",\"保存到我的盘\":\"SAVE TO MY DRIVE\",\"儲存到我的磁碟\":\"SAVE TO MY DRIVE\",\"GUARDAR EN MI UNIDAD\":\"SAVE TO MY DRIVE\",\"SEARCH\":\"SEARCH\",\"BUSCAR\":\"SEARCH\",\"SEARCHING\":\"SEARCHING\",\"搜索中\":\"SEARCHING\",\"搜尋中\":\"SEARCHING\",\"BUSCANDO\":\"SEARCHING\",\"UPDATING\":\"UPDATING\",\"更新中\":\"UPDATING\",\"ACTUALIZANDO\":\"UPDATING\",\"Save as...\":\"Save as...\",\"另存为…\":\"Save as...\",\"另存為…\":\"Save as...\",\"Guardar como…\":\"Save as...\",\"Select a Crate or Playlist in browse view and assign it to this playlist deck.\":\"Select a Crate or Playlist in browse view and assign it to this playlist deck.\",\"在浏览界面选择一个 Crate 或歌单，并分配给这个歌单碟机。\":\"Select a Crate or Playlist in browse view and assign it to this playlist deck.\",\"在瀏覽介面選擇一個 Crate 或歌單，並指派給這個歌單碟機。\":\"Select a Crate or Playlist in browse view and assign it to this playlist deck.\",\"Elige un Crate o una lista en el explorador y asígnalo a este Playlist Deck.\":\"Select a Crate or Playlist in browse view and assign it to this playlist deck.\",\"Select device to collect saved recordings\":\"Select device to collect saved recordings\",\"选择保存录音的设备\":\"Select device to collect saved recordings\",\"選擇儲存錄音的裝置\":\"Select device to collect saved recordings\",\"Elige el dispositivo donde guardar las grabaciones\":\"Select device to collect saved recordings\",\"Shift Left\":\"Shift Left\",\"左移\":\"Shift Left\",\"Desplazar a la izquierda\":\"Shift Left\",\"Shift Right\":\"Shift Right\",\"右移\":\"Shift Right\",\"Desplazar a la derecha\":\"Shift Right\",\"Skip profile login\":\"Skip profile login\",\"跳过账号登录\":\"Skip profile login\",\"略過帳號登入\":\"Skip profile login\",\"Omitir inicio de sesión del perfil\":\"Skip profile login\",\"Storage Used\":\"Storage Used\",\"已用空间\":\"Storage Used\",\"已用空間\":\"Storage Used\",\"Almacenamiento usado\":\"Storage Used\",\"Stream Limit Reached\":\"Stream Limit Reached\",\"已达到同时播放上限\":\"Stream Limit Reached\",\"已達同時播放上限\":\"Stream Limit Reached\",\"Límite de streams alcanzado\":\"Stream Limit Reached\",\"Streaming quality mismatch\":\"Streaming quality mismatch\",\"流媒体音质不一致\":\"Streaming quality mismatch\",\"串流音質不一致\":\"Streaming quality mismatch\",\"Calidad de streaming distinta\":\"Streaming quality mismatch\",\"Subscription level insufficient.\":\"Subscription level insufficient.\",\"订阅等级不足。\":\"Subscription level insufficient.\",\"訂閱等級不足。\":\"Subscription level insufficient.\",\"Nivel de suscripción insuficiente.\":\"Subscription level insufficient.\",\"Tap Tempo\":\"Tap Tempo\",\"手动打拍测速\":\"Tap Tempo\",\"手動打拍測速\":\"Tap Tempo\",\"The following peripherals did not come online during boot\":\"The following peripherals did not come online during boot\",\"以下外设在启动时未上线\":\"The following peripherals did not come online during boot\",\"以下周邊裝置在開機時未上線\":\"The following peripherals did not come online during boot\",\"Los siguientes periféricos no se conectaron durante el arranque\":\"The following peripherals did not come online during boot\",\"The following track is too long and can not be downloaded.\":\"The following track is too long and can not be downloaded.\",\"以下曲目过长，无法下载。\":\"The following track is too long and can not be downloaded.\",\"以下曲目過長，無法下載。\":\"The following track is too long and can not be downloaded.\",\"La siguiente pista es demasiado larga y no se puede descargar.\":\"The following track is too long and can not be downloaded.\",\"The pairing process may require a short wait time after approval.\":\"The pairing process may require a short wait time after approval.\",\"批准后配对可能需要稍等片刻。\":\"The pairing process may require a short wait time after approval.\",\"核准後配對可能需要稍等片刻。\":\"The pairing process may require a short wait time after approval.\",\"El emparejamiento puede tardar un poco tras la aprobación.\":\"The pairing process may require a short wait time after approval.\",\"The track length for the selected quality is too long.\":\"The track length for the selected quality is too long.\",\"所选音质下曲目时长过长。\":\"The track length for the selected quality is too long.\",\"所選音質下曲目長度過長。\":\"The track length for the selected quality is too long.\",\"La pista es demasiado larga para la calidad seleccionada.\":\"The track length for the selected quality is too long.\",\"This type of list or source is not supported for use with Playlist Bank.\":\"This type of list or source is not supported for use with Playlist Bank.\",\"Playlist Bank 不支持此类列表或来源。\":\"This type of list or source is not supported for use with Playlist Bank.\",\"Playlist Bank 不支援此類清單或來源。\":\"This type of list or source is not supported for use with Playlist Bank.\",\"Este tipo de lista u origen no se puede usar con Playlist Bank.\":\"This type of list or source is not supported for use with Playlist Bank.\",\"To reduce search time, please select only fields in which you wish to search.\":\"To reduce search time, please select only fields in which you wish to search.\",\"为缩短搜索时间，请只勾选需要搜索的字段。\":\"To reduce search time, please select only fields in which you wish to search.\",\"為縮短搜尋時間，請只勾選需要搜尋的欄位。\":\"To reduce search time, please select only fields in which you wish to search.\",\"Para buscar más rápido, elige solo los campos en los que quieras buscar.\":\"To reduce search time, please select only fields in which you wish to search.\",\"To start playback, press play on deck.\":\"To start playback, press play on deck.\",\"按碟机上的播放键开始播放。\":\"To start playback, press play on deck.\",\"按碟機上的播放鍵開始播放。\":\"To start playback, press play on deck.\",\"Para empezar, pulsa play en el deck.\":\"To start playback, press play on deck.\",\"Touch and hold the Engine DJ logo to turn on\":\"Touch and hold the Engine DJ logo to turn on\",\"长按 Engine DJ 标志开机\":\"Touch and hold the Engine DJ logo to turn on\",\"長按 Engine DJ 標誌開機\":\"Touch and hold the Engine DJ logo to turn on\",\"Mantén pulsado el logo de Engine DJ para encender\":\"Touch and hold the Engine DJ logo to turn on\",\"Track Too Long\":\"Track Too Long\",\"曲目过长\":\"Track Too Long\",\"曲目過長\":\"Track Too Long\",\"Pista demasiado larga\":\"Track Too Long\",\"Tracks may be hidden by Match\":\"Tracks may be hidden by Match\",\"部分曲目可能被 Match 隐藏\":\"Tracks may be hidden by Match\",\"部分曲目可能被 Match 隱藏\":\"Tracks may be hidden by Match\",\"Match puede estar ocultando pistas\":\"Tracks may be hidden by Match\",\"Update To Latest Database\":\"Update To Latest Database\",\"更新到最新数据库\":\"Update To Latest Database\",\"更新到最新資料庫\":\"Update To Latest Database\",\"Actualizar a la última base de datos\":\"Update To Latest Database\",\"Using a web browser on your mobile device or computer, please go to:\":\"Using a web browser on your mobile device or computer, please go to:\",\"请在手机或电脑的浏览器中打开：\":\"Using a web browser on your mobile device or computer, please go to:\",\"請在手機或電腦的瀏覽器中開啟：\":\"Using a web browser on your mobile device or computer, please go to:\",\"Desde el navegador de tu móvil u ordenador, ve a:\":\"Using a web browser on your mobile device or computer, please go to:\",\"Visit\":\"Visit\",\"访问\":\"Visit\",\"造訪\":\"Visit\",\"Visita\":\"Visit\",\"WAITING FOR \":\"WAITING FOR \",\"等待 \":\"WAITING FOR \",\"ESPERANDO A \":\"WAITING FOR \",\"Warning\":\"Warning\",\"警告\":\"Warning\",\"Aviso\":\"Warning\",\"Welcome to Engine DJ\":\"Welcome to Engine DJ\",\"欢迎使用 Engine DJ\":\"Welcome to Engine DJ\",\"歡迎使用 Engine DJ\":\"Welcome to Engine DJ\",\"Te damos la bienvenida a Engine DJ\":\"Welcome to Engine DJ\",\"Would you like to stop the current download to load this new track?\":\"Would you like to stop the current download to load this new track?\",\"要停止当前下载并加载这首新曲目吗？\":\"Would you like to stop the current download to load this new track?\",\"要停止目前下載並載入這首新曲目嗎？\":\"Would you like to stop the current download to load this new track?\",\"¿Quieres detener la descarga actual para cargar esta pista nueva?\":\"Would you like to stop the current download to load this new track?\",\"Your recording was saved to the destination\":\"Your recording was saved to the destination\",\"录音已保存到目标位置\":\"Your recording was saved to the destination\",\"錄音已儲存到目標位置\":\"Your recording was saved to the destination\",\"Tu grabación se ha guardado en el destino\":\"Your recording was saved to the destination\",\"and use the code below to activate this device.\":\"and use the code below to activate this device.\",\"并输入下面的代码激活这台设备。\":\"and use the code below to activate this device.\",\"並輸入下方的代碼啟用這台裝置。\":\"and use the code below to activate this device.\",\"e introduce el código de abajo para activar este dispositivo.\":\"and use the code below to activate this device.\",\"High-speed SD card\":\"High-speed SD card\",\"高速 SD 卡模式\":\"High-speed SD card\",\"Tarjeta SD de alta velocidad\":\"High-speed SD card\",\"Experimental: faster SD card reading (about 2x). Turn off if the SD card is not recognised.\":\"Experimental: faster SD card reading (about 2x). Turn off if the SD card is not recognised.\",\"实验性：加快 SD 卡读取速度（约 2 倍）。若无法识别 SD 卡请关闭。\":\"Experimental: faster SD card reading (about 2x). Turn off if the SD card is not recognised.\",\"實驗性：加快 SD 卡讀取速度（約 2 倍）。若無法辨識 SD 卡請關閉。\":\"Experimental: faster SD card reading (about 2x). Turn off if the SD card is not recognised.\",\"Experimental: lectura más rápida de tarjetas SD (aprox. 2x). Desactívalo si no se reconoce la tarjeta SD.\":\"Experimental: faster SD card reading (about 2x). Turn off if the SD card is not recognised.\",\"Applies at next start or SD insert\":\"Applies at next start or SD insert\",\"将在下次启动或重新插入 SD 卡时生效\":\"Applies at next start or SD insert\",\"將在下次啟動或重新插入 SD 卡時生效\":\"Applies at next start or SD insert\",\"Se aplicará al próximo inicio o al insertar la tarjeta SD\":\"Applies at next start or SD insert\",\"Remote access\":\"Remote access\",\"远程访问\":\"Remote access\",\"遠端存取\":\"Remote access\",\"Acceso remoto\":\"Remote access\",\"Scan to open the console\":\"Scan to open the console\",\"扫码打开控制台\":\"Scan to open the console\",\"掃碼開啟控制台\":\"Scan to open the console\",\"Escanea para abrir la consola\":\"Scan to open the console\",\"Scan the QR code at the bottom of About / Update to open the console\":\"Scan the QR code at the bottom of About / Update to open the console\",\"可在「关于 / 更新」最下方扫码进入控制台\":\"Scan the QR code at the bottom of About / Update to open the console\",\"可在「關於 / 更新」最下方掃碼進入控制台\":\"Scan the QR code at the bottom of About / Update to open the console\",\"Escanea el código QR al final de Acerca de / Actualizar para abrir la consola\":\"Scan the QR code at the bottom of About / Update to open the console\",\"Starting…\":\"Starting…\",\"正在启动…\":\"Starting…\",\"正在啟動…\":\"Starting…\",\"Iniciando…\":\"Starting…\",\"Error\":\"Error\",\"错误\":\"Error\",\"錯誤\":\"Error\"}", "zh-Hans": "{\"24 Hour Clock\":\"24 小时制\",\"24 小时制\":\"24 小时制\",\"24 小時制\":\"24 小时制\",\"Reloj de 24 horas\":\"24 小时制\",\"4-Deck Waveform\":\"四轨波形显示\",\"四轨波形显示\":\"四轨波形显示\",\"四軌波形顯示\":\"四轨波形显示\",\"Forma de onda de 4 decks\":\"四轨波形显示\",\"About / Update\":\"关于 / 更新\",\"关于 / 更新\":\"关于 / 更新\",\"關於 / 更新\":\"关于 / 更新\",\"Acerca de / Actualizar\":\"关于 / 更新\",\"Account\":\"账号\",\"账号\":\"账号\",\"帳號\":\"账号\",\"Cuenta\":\"账号\",\"Added\":\"添加日期\",\"添加日期\":\"添加日期\",\"新增日期\":\"添加日期\",\"Añadido\":\"添加日期\",\"Album\":\"专辑\",\"专辑\":\"专辑\",\"專輯\":\"专辑\",\"Álbum\":\"专辑\",\"Are you sure you want to log out of your Engine DJ Profile?\":\"确定要退出 Engine DJ 账号吗？\",\"确定要退出 Engine DJ 账号吗？\":\"确定要退出 Engine DJ 账号吗？\",\"確定要登出 Engine DJ 帳號嗎？\":\"确定要退出 Engine DJ 账号吗？\",\"¿Seguro que deseas cerrar sesión de tu perfil Engine DJ?\":\"确定要退出 Engine DJ 账号吗？\",\"Assign Input to\":\"输入分配到\",\"输入分配到\":\"输入分配到\",\"輸入分配到\":\"输入分配到\",\"Asignar entrada a\":\"输入分配到\",\"Attenuation\":\"衰减\",\"衰减\":\"衰减\",\"衰減\":\"衰减\",\"Atenuación\":\"衰减\",\"Auto Connect\":\"自动连接\",\"自动连接\":\"自动连接\",\"自動連線\":\"自动连接\",\"Conexión automática\":\"自动连接\",\"Bass\":\"低音\",\"低音\":\"低音\",\"Graves\":\"低音\",\"Battery Charging\":\"电池充电中\",\"电池充电中\":\"电池充电中\",\"電池充電中\":\"电池充电中\",\"Cargando batería\":\"电池充电中\",\"Battery Power\":\"电池供电\",\"电池供电\":\"电池供电\",\"電池供電\":\"电池供电\",\"Alimentación por batería\":\"电池供电\",\"Battery level is low\":\"电池电量低\",\"电池电量低\":\"电池电量低\",\"電池電量低\":\"电池电量低\",\"Nivel de batería bajo\":\"电池电量低\",\"Beat Grid Edit\":\"节拍网格编辑\",\"节拍网格编辑\":\"节拍网格编辑\",\"節拍網格編輯\":\"节拍网格编辑\",\"Editar Beat Grid\":\"节拍网格编辑\",\"Bluetooth\":\"蓝牙\",\"蓝牙\":\"蓝牙\",\"藍牙\":\"蓝牙\",\"Bluetooth Device Volume\":\"蓝牙设备音量\",\"蓝牙设备音量\":\"蓝牙设备音量\",\"藍牙裝置音量\":\"蓝牙设备音量\",\"Volumen Bluetooth\":\"蓝牙设备音量\",\"BPM Decimals\":\"BPM 小数位数\",\"BPM 小数位数\":\"BPM 小数位数\",\"BPM 小數位數\":\"BPM 小数位数\",\"Decimales de BPM\":\"BPM 小数位数\",\"BPM Filter Tolerance\":\"BPM 筛选容差\",\"BPM 筛选容差\":\"BPM 筛选容差\",\"BPM 篩選容差\":\"BPM 筛选容差\",\"Tolerancia de filtro BPM\":\"BPM 筛选容差\",\"BPM Range\":\"BPM 范围\",\"BPM 范围\":\"BPM 范围\",\"BPM 範圍\":\"BPM 范围\",\"Rango de BPM\":\"BPM 范围\",\"CANCEL\":\"取消\",\"取消\":\"取消\",\"CANCELAR\":\"取消\",\"CLEAR\":\"清除\",\"清除\":\"清除\",\"BORRAR\":\"清除\",\"CLOSE\":\"关闭\",\"关闭\":\"关闭\",\"關閉\":\"关闭\",\"CERRAR\":\"关闭\",\"Calibrate\":\"校准\",\"校准\":\"校准\",\"校準\":\"校准\",\"Calibrar\":\"校准\",\"Calibrate Crossfader\":\"校准交叉推子\",\"校准交叉推子\":\"校准交叉推子\",\"校準交叉推桿\":\"校准交叉推子\",\"Calibrar crossfader\":\"校准交叉推子\",\"Calibrating platter touch sensitivity\":\"正在校准转盘触摸灵敏度\",\"正在校准转盘触摸灵敏度\":\"正在校准转盘触摸灵敏度\",\"正在校準轉盤觸控靈敏度\":\"正在校准转盘触摸灵敏度\",\"Calibrando sensibilidad táctil del plato\":\"正在校准转盘触摸灵敏度\",\"Cancel\":\"取消\",\"Cancelar\":\"取消\",\"Change Storage Device\":\"更换存储设备\",\"更换存储设备\":\"更换存储设备\",\"更換儲存裝置\":\"更换存储设备\",\"Cambiar dispositivo de almacenamiento\":\"更换存储设备\",\"Clear Database\":\"清空数据库\",\"清空数据库\":\"清空数据库\",\"清空資料庫\":\"清空数据库\",\"Borrar base de datos\":\"清空数据库\",\"Clear Prepare list?\":\"清空准备列表？\",\"清空准备列表？\":\"清空准备列表？\",\"清空準備清單？\":\"清空准备列表？\",\"¿Borrar lista de preparación?\":\"清空准备列表？\",\"Clear Waveform/Cue/Loop data\":\"清除波形/Cue/Loop 数据\",\"清除波形/Cue/Loop 数据\":\"清除波形/Cue/Loop 数据\",\"清除波形/Cue/Loop 資料\":\"清除波形/Cue/Loop 数据\",\"Borrar datos de forma de onda/Cue/Loop\":\"清除波形/Cue/Loop 数据\",\"Close\":\"关闭\",\"Cerrar\":\"关闭\",\"Cloud\":\"云端\",\"云端\":\"云端\",\"雲端\":\"云端\",\"Nube\":\"云端\",\"Collection\":\"曲库\",\"曲库\":\"曲库\",\"曲庫\":\"曲库\",\"Colección\":\"曲库\",\"Comment\":\"备注\",\"备注\":\"备注\",\"備註\":\"备注\",\"Comentario\":\"备注\",\"Computer Mode\":\"电脑模式\",\"电脑模式\":\"电脑模式\",\"電腦模式\":\"电脑模式\",\"Modo ordenador\":\"电脑模式\",\"Confirm\":\"确认\",\"确认\":\"确认\",\"確認\":\"确认\",\"Confirmar\":\"确认\",\"Connect New Sources\":\"连接新来源\",\"连接新来源\":\"连接新来源\",\"連接新來源\":\"连接新来源\",\"Conectar nuevas fuentes\":\"连接新来源\",\"Connection\":\"连接\",\"连接\":\"连接\",\"連線\":\"连接\",\"Conexión\":\"连接\",\"Continue\":\"连续播放\",\"连续播放\":\"连续播放\",\"連續播放\":\"连续播放\",\"Continuar\":\"连续播放\",\"Cue Solo Mode\":\"Cue 独听模式\",\"Cue 独听模式\":\"Cue 独听模式\",\"Cue 獨聽模式\":\"Cue 独听模式\",\"Modo Cue Solo\":\"Cue 独听模式\",\"Current\":\"当前\",\"当前\":\"当前\",\"目前\":\"当前\",\"Actual\":\"当前\",\"Database is up to date.\":\"数据库已是最新。\",\"数据库已是最新。\":\"数据库已是最新。\",\"資料庫已是最新。\":\"数据库已是最新。\",\"La base de datos está actualizada.\":\"数据库已是最新。\",\"Database not found.\":\"未找到数据库。\",\"未找到数据库。\":\"未找到数据库。\",\"找不到資料庫。\":\"未找到数据库。\",\"Base de datos no encontrada.\":\"未找到数据库。\",\"Date\":\"日期\",\"日期\":\"日期\",\"Fecha\":\"日期\",\"Day Mode\":\"日间模式\",\"日间模式\":\"日间模式\",\"日間模式\":\"日间模式\",\"Modo día\":\"日间模式\",\"Decks\":\"碟机\",\"碟机\":\"碟机\",\"碟機\":\"碟机\",\"Decrease BPM\":\"降低 BPM\",\"降低 BPM\":\"降低 BPM\",\"Disminuir BPM\":\"降低 BPM\",\"Default Beat Jump Size\":\"默认节拍跳跃长度\",\"默认节拍跳跃长度\":\"默认节拍跳跃长度\",\"預設節拍跳躍長度\":\"默认节拍跳跃长度\",\"Tamaño de beat jump inicial\":\"默认节拍跳跃长度\",\"Default Loop Size\":\"默认 Loop 长度\",\"默认 Loop 长度\":\"默认 Loop 长度\",\"預設 Loop 長度\":\"默认 Loop 长度\",\"Tamaño de loop inicial\":\"默认 Loop 长度\",\"Default Scratch Mode\":\"默认搓碟模式\",\"默认搓碟模式\":\"默认搓碟模式\",\"預設刷碟模式\":\"默认搓碟模式\",\"Modo scratch predeterminado\":\"默认搓碟模式\",\"Default Speed Range\":\"默认变速范围\",\"默认变速范围\":\"默认变速范围\",\"預設變速範圍\":\"默认变速范围\",\"Rango de velocidad predeterminado\":\"默认变速范围\",\"Device\":\"设备\",\"设备\":\"设备\",\"裝置\":\"设备\",\"Dispositivo\":\"设备\",\"Device Storage\":\"设备存储\",\"设备存储\":\"设备存储\",\"裝置儲存\":\"设备存储\",\"Almacenamiento del dispositivo\":\"设备存储\",\"Devices\":\"设备\",\"Dispositivos\":\"设备\",\"Display Album Art\":\"显示专辑封面\",\"显示专辑封面\":\"显示专辑封面\",\"顯示專輯封面\":\"显示专辑封面\",\"Mostrar carátula\":\"显示专辑封面\",\"Done\":\"完成\",\"完成\":\"完成\",\"Hecho\":\"完成\",\"DONE\":\"完成\",\"HECHO\":\"完成\",\"Double BPM\":\"BPM 翻倍\",\"BPM 翻倍\":\"BPM 翻倍\",\"BPM 加倍\":\"BPM 翻倍\",\"Doble de BPM\":\"BPM 翻倍\",\"Download in progress\":\"正在下载\",\"正在下载\":\"正在下载\",\"正在下載\":\"正在下载\",\"Descarga en curso\":\"正在下载\",\"Download Interrupted\":\"下载已中断\",\"下载已中断\":\"下载已中断\",\"下載已中斷\":\"下载已中断\",\"Descarga interrumpida\":\"下载已中断\",\"Eject\":\"弹出\",\"弹出\":\"弹出\",\"退出\":\"弹出\",\"Expulsar\":\"弹出\",\"Eject anyway\":\"仍然弹出\",\"仍然弹出\":\"仍然弹出\",\"仍然退出\":\"仍然弹出\",\"Expulsar de todos modos\":\"仍然弹出\",\"Eject track\":\"卸载曲目\",\"卸载曲目\":\"卸载曲目\",\"卸載曲目\":\"卸载曲目\",\"Expulsar pista\":\"卸载曲目\",\"Enabled\":\"已启用\",\"已启用\":\"已启用\",\"已啟用\":\"已启用\",\"Habilitado\":\"已启用\",\"Encoder Behavior\":\"旋钮行为\",\"旋钮行为\":\"旋钮行为\",\"旋鈕行為\":\"旋钮行为\",\"Comportamiento del selector\":\"旋钮行为\",\"Engine Lighting\":\"Engine 灯光\",\"Engine 灯光\":\"Engine 灯光\",\"Engine 燈光\":\"Engine 灯光\",\"Iluminación Engine\":\"Engine 灯光\",\"Factory Reset\":\"恢复出厂设置\",\"恢复出厂设置\":\"恢复出厂设置\",\"恢復原廠設定\":\"恢复出厂设置\",\"Restablecer a fábrica\":\"恢复出厂设置\",\"Failed to load track\":\"曲目加载失败\",\"曲目加载失败\":\"曲目加载失败\",\"曲目載入失敗\":\"曲目加载失败\",\"Error al cargar la pista\":\"曲目加载失败\",\"Features\":\"功能\",\"功能\":\"功能\",\"Funciones\":\"功能\",\"Fetching more content..\":\"正在加载更多内容…\",\"正在加载更多内容…\":\"正在加载更多内容…\",\"正在載入更多內容…\":\"正在加载更多内容…\",\"Cargando más contenido…\":\"正在加载更多内容…\",\"Fetching more tracks...\":\"正在加载更多曲目…\",\"正在加载更多曲目…\":\"正在加载更多曲目…\",\"正在載入更多曲目…\":\"正在加载更多曲目…\",\"Cargando más pistas…\":\"正在加载更多曲目…\",\"Fetching...\":\"正在加载…\",\"正在加载…\":\"正在加载…\",\"正在載入…\":\"正在加载…\",\"Cargando…\":\"加载中…\",\"File Type\":\"文件类型\",\"文件类型\":\"文件类型\",\"檔案類型\":\"文件类型\",\"Tipo de archivo\":\"文件类型\",\"File unavailable.\":\"文件不可用。\",\"文件不可用。\":\"文件不可用。\",\"檔案無法使用。\":\"文件不可用。\",\"Archivo no disponible.\":\"文件不可用。\",\"Files\":\"文件\",\"文件\":\"文件\",\"檔案\":\"文件\",\"Archivos\":\"文件\",\"Filters\":\"筛选\",\"筛选\":\"筛选\",\"篩選\":\"筛选\",\"Filtros\":\"筛选\",\"Firmware Update Mode\":\"固件更新模式\",\"固件更新模式\":\"固件更新模式\",\"韌體更新模式\":\"固件更新模式\",\"Modo de actualización de firmware\":\"固件更新模式\",\"Folder\":\"文件夹\",\"文件夹\":\"文件夹\",\"資料夾\":\"文件夹\",\"Carpeta\":\"文件夹\",\"Force\":\"强制\",\"强制\":\"强制\",\"強制\":\"强制\",\"Forzar\":\"强制\",\"General Settings\":\"常规设置\",\"常规设置\":\"常规设置\",\"一般設定\":\"常规设置\",\"Ajustes generales\":\"常规设置\",\"Genre\":\"流派\",\"流派\":\"流派\",\"曲風\":\"流派\",\"Género\":\"流派\",\"Half BPM\":\"BPM 减半\",\"BPM 减半\":\"BPM 减半\",\"BPM 減半\":\"BPM 减半\",\"Mitad de BPM\":\"BPM 减半\",\"Headphone Gain\":\"耳机增益\",\"耳机增益\":\"耳机增益\",\"耳機增益\":\"耳机增益\",\"Ganancia de auriculares\":\"耳机增益\",\"Hide Played\":\"隐藏已播放\",\"隐藏已播放\":\"隐藏已播放\",\"隱藏已播放\":\"隐藏已播放\",\"Ocultar reproducidas\":\"隐藏已播放\",\"Hide Title/Artist\":\"隐藏歌名/歌手\",\"隐藏歌名/歌手\":\"隐藏歌名/歌手\",\"隱藏歌名/歌手\":\"隐藏歌名/歌手\",\"Ocultar título/artista\":\"隐藏歌名/歌手\",\"History\":\"历史记录\",\"历史记录\":\"历史记录\",\"歷史紀錄\":\"历史记录\",\"Historial\":\"历史记录\",\"Ignore\":\"忽略\",\"忽略\":\"忽略\",\"Ignorar\":\"忽略\",\"Import\":\"导入\",\"导入\":\"导入\",\"匯入\":\"导入\",\"Importar\":\"导入\",\"Increase BPM\":\"提高 BPM\",\"提高 BPM\":\"提高 BPM\",\"Aumentar BPM\":\"提高 BPM\",\"Info\":\"信息\",\"信息\":\"信息\",\"資訊\":\"信息\",\"Join\":\"加入\",\"加入\":\"加入\",\"Conectar\":\"加入\",\"Key\":\"调性\",\"调性\":\"调性\",\"調性\":\"调性\",\"Tonalidad\":\"调性\",\"Key Adjust\":\"调性调整\",\"调性调整\":\"调性调整\",\"調性調整\":\"调性调整\",\"Ajuste de tonalidad\":\"调性调整\",\"Key Filter\":\"调性筛选\",\"调性筛选\":\"调性筛选\",\"調性篩選\":\"调性筛选\",\"Filtro de tonalidad\":\"调性筛选\",\"Key Notation\":\"调性记法\",\"调性记法\":\"调性记法\",\"調性記法\":\"调性记法\",\"Notación de tonalidad\":\"调性记法\",\"Key Sync Mode\":\"调性同步模式\",\"调性同步模式\":\"调性同步模式\",\"調性同步模式\":\"调性同步模式\",\"Modo Key Sync\":\"调性同步模式\",\"LOG IN\":\"登录\",\"登录\":\"登录\",\"登入\":\"登录\",\"INICIAR SESIÓN\":\"登录\",\"LOG OUT\":\"退出登录\",\"退出登录\":\"退出登录\",\"登出\":\"退出登录\",\"CERRAR SESIÓN\":\"退出登录\",\"Label\":\"厂牌\",\"厂牌\":\"厂牌\",\"廠牌\":\"厂牌\",\"Sello\":\"厂牌\",\"Large\":\"大\",\"大\":\"大\",\"Grande\":\"大\",\"Legal\":\"法律信息\",\"法律信息\":\"法律信息\",\"法律資訊\":\"法律信息\",\"Lighting\":\"灯光\",\"灯光\":\"灯光\",\"燈光\":\"灯光\",\"Iluminación\":\"灯光\",\"Live Stream\":\"直播推流\",\"直播推流\":\"直播推流\",\"Transmisión en directo\":\"直播推流\",\"Lock Playing Deck\":\"锁定播放中的碟机\",\"锁定播放中的碟机\":\"锁定播放中的碟机\",\"鎖定播放中的碟機\":\"锁定播放中的碟机\",\"Bloquear deck en reproducción\":\"锁定播放中的碟机\",\"Log In\":\"登录\",\"Iniciar sesión\":\"登录\",\"Logged Out\":\"已退出登录\",\"已退出登录\":\"已退出登录\",\"已登出\":\"已退出登录\",\"Sesión cerrada\":\"已退出登录\",\"Login Failed\":\"登录失败\",\"登录失败\":\"登录失败\",\"登入失敗\":\"登录失败\",\"Error de inicio de sesión\":\"登录失败\",\"Lost Connection\":\"连接已断开\",\"连接已断开\":\"连接已断开\",\"連線已中斷\":\"连接已断开\",\"Conexión perdida\":\"连接已断开\",\"Maintain Play State on Load\":\"加载时保持播放状态\",\"加载时保持播放状态\":\"加载时保持播放状态\",\"載入時保持播放狀態\":\"加载时保持播放状态\",\"Mantener estado de reproducción al cargar\":\"加载时保持播放状态\",\"Match to Deck\":\"匹配到碟机\",\"匹配到碟机\":\"匹配到碟机\",\"比對到碟機\":\"匹配到碟机\",\"Igualar al deck\":\"匹配到碟机\",\"Mid\":\"中\",\"中\":\"中\",\"Medios\":\"中\",\"Mixer\":\"混音台\",\"混音台\":\"混音台\",\"混音器\":\"混音台\",\"Mezclador\":\"混音台\",\"Motorized Platter Start\":\"电动转盘启动\",\"电动转盘启动\":\"电动转盘启动\",\"電動轉盤啟動\":\"电动转盘启动\",\"Arranque del plato motorizado\":\"电动转盘启动\",\"Name\":\"名称\",\"名称\":\"名称\",\"名稱\":\"名称\",\"Nombre\":\"名称\",\"Needle Lock\":\"唱针锁定\",\"唱针锁定\":\"唱针锁定\",\"唱針鎖定\":\"唱针锁定\",\"Bloqueo de aguja\":\"唱针锁定\",\"Network\":\"网络\",\"网络\":\"网络\",\"網路\":\"网络\",\"Red\":\"网络\",\"New features available\":\"有新功能可用\",\"有新功能可用\":\"有新功能可用\",\"Nuevas funciones disponibles\":\"有新功能可用\",\"No Files Found\":\"未找到文件\",\"未找到文件\":\"未找到文件\",\"找不到檔案\":\"未找到文件\",\"No se encontraron archivos\":\"未找到文件\",\"No History Lists Found\":\"未找到历史列表\",\"未找到历史列表\":\"未找到历史列表\",\"找不到歷史清單\":\"未找到历史列表\",\"No se encontraron listas de historial\":\"未找到历史列表\",\"No Playlists Found\":\"未找到歌单\",\"未找到歌单\":\"未找到歌单\",\"找不到歌單\":\"未找到歌单\",\"No se encontraron listas de reproducción\":\"未找到歌单\",\"No Search Results\":\"无搜索结果\",\"无搜索结果\":\"无搜索结果\",\"沒有搜尋結果\":\"无搜索结果\",\"Sin resultados de búsqueda\":\"无搜索结果\",\"No Tracks Found\":\"未找到曲目\",\"未找到曲目\":\"未找到曲目\",\"找不到曲目\":\"未找到曲目\",\"No se encontraron pistas\":\"未找到曲目\",\"No tracks on this folder level.\\\\nTracks may be contained in subfolders.\":\"此文件夹层级没有曲目。\\\\n曲目可能在子文件夹中。\",\"此文件夹层级没有曲目。\\\\n曲目可能在子文件夹中。\":\"此文件夹层级没有曲目。\\\\n曲目可能在子文件夹中。\",\"此資料夾層級沒有曲目。\\\\n曲目可能在子資料夾中。\":\"此文件夹层级没有曲目。\\\\n曲目可能在子文件夹中。\",\"No hay pistas en este nivel de carpeta.\\\\nLas pistas pueden estar en subcarpetas.\":\"此文件夹层级没有曲目。\\\\n曲目可能在子文件夹中。\",\"Select a year or month folder, or a history list to view history content.\":\"选择年份或月份文件夹，或历史记录列表，以查看历史内容。\",\"选择年份或月份文件夹，或历史记录列表，以查看历史内容。\":\"选择年份或月份文件夹，或历史记录列表，以查看历史内容。\",\"選擇年份或月份資料夾，或歷史紀錄清單，以查看歷史內容。\":\"选择年份或月份文件夹，或历史记录列表，以查看历史内容。\",\"Selecciona una carpeta de año o mes, o una lista del historial, para ver su contenido.\":\"选择年份或月份文件夹，或历史记录列表，以查看历史内容。\",\"No connection\":\"无连接\",\"无连接\":\"无连接\",\"沒有連線\":\"无连接\",\"Sin conexión\":\"无连接\",\"No network connection was detected.\":\"未检测到网络连接。\",\"未检测到网络连接。\":\"未检测到网络连接。\",\"未偵測到網路連線。\":\"未检测到网络连接。\",\"No se detectó ninguna conexión de red.\":\"未检测到网络连接。\",\"Not Enough Disk Space\":\"磁盘空间不足\",\"磁盘空间不足\":\"磁盘空间不足\",\"磁碟空間不足\":\"磁盘空间不足\",\"Espacio insuficiente en disco\":\"磁盘空间不足\",\"Nudge Sensitivity\":\"微调灵敏度\",\"微调灵敏度\":\"微调灵敏度\",\"微調靈敏度\":\"微调灵敏度\",\"Sensibilidad de nudge\":\"微调灵敏度\",\"Ok\":\"确定\",\"确定\":\"确定\",\"確定\":\"确定\",\"Aceptar\":\"确定\",\"On Air Mode\":\"On Air 模式\",\"On Air 模式\":\"On Air 模式\",\"Modo On Air\":\"On Air 模式\",\"Open\":\"打开\",\"打开\":\"打开\",\"開啟\":\"打开\",\"Abrir\":\"打开\",\"Other\":\"其他\",\"其他\":\"其他\",\"Otros\":\"其他\",\"Output Equalizer\":\"输出均衡器\",\"输出均衡器\":\"输出均衡器\",\"輸出等化器\":\"输出均衡器\",\"Ecualizador de salida\":\"输出均衡器\",\"Pad Lock\":\"打击垫锁定\",\"打击垫锁定\":\"打击垫锁定\",\"打擊墊鎖定\":\"打击垫锁定\",\"Bloqueo de pads\":\"打击垫锁定\",\"Pairing Failed\":\"配对失败\",\"配对失败\":\"配对失败\",\"配對失敗\":\"配对失败\",\"Error de emparejamiento\":\"配对失败\",\"Password\":\"密码\",\"密码\":\"密码\",\"密碼\":\"密码\",\"Contraseña\":\"密码\",\"Paused\":\"已暂停\",\"已暂停\":\"已暂停\",\"已暫停\":\"已暂停\",\"En pausa\":\"已暂停\",\"Paused Hot Cue Behavior\":\"暂停时 Hot Cue 行为\",\"暂停时 Hot Cue 行为\":\"暂停时 Hot Cue 行为\",\"暫停時 Hot Cue 行為\":\"暂停时 Hot Cue 行为\",\"Comportamiento de Hot Cue en pausa\":\"暂停时 Hot Cue 行为\",\"Paused Saved Loop Behavior\":\"暂停时 Saved Loop 行为\",\"暂停时 Saved Loop 行为\":\"暂停时 Saved Loop 行为\",\"暫停時 Saved Loop 行為\":\"暂停时 Saved Loop 行为\",\"Comportamiento de Saved Loop en pausa\":\"暂停时 Saved Loop 行为\",\"Performance Pads\":\"演奏打击垫\",\"演奏打击垫\":\"演奏打击垫\",\"演奏打擊墊\":\"演奏打击垫\",\"Pads de actuación\":\"演奏打击垫\",\"Pitch Bend Behavior\":\"变速微调行为\",\"变速微调行为\":\"变速微调行为\",\"變速微調行為\":\"变速微调行为\",\"Comportamiento de Pitch Bend\":\"变速微调行为\",\"Pitch Control Type\":\"变速键功能\",\"变速键功能\":\"变速键功能\",\"變速鍵功能\":\"变速键功能\",\"Tipo de control de pitch\":\"变速键功能\",\"Pitch Range\":\"变速范围\",\"变速范围\":\"变速范围\",\"變速範圍\":\"变速范围\",\"Rango de pitch\":\"变速范围\",\"Platter Touch Sensitivity\":\"转盘触摸灵敏度\",\"转盘触摸灵敏度\":\"转盘触摸灵敏度\",\"轉盤觸控靈敏度\":\"转盘触摸灵敏度\",\"Sensibilidad táctil del plato\":\"转盘触摸灵敏度\",\"Player #\":\"碟机编号 #\",\"碟机编号 #\":\"碟机编号 #\",\"碟機編號 #\":\"碟机编号 #\",\"Reproductor #\":\"碟机编号 #\",\"Playhead Position\":\"播放头位置\",\"播放头位置\":\"播放头位置\",\"播放頭位置\":\"播放头位置\",\"Posición del cabezal\":\"播放头位置\",\"Playlists\":\"歌单\",\"歌单\":\"歌单\",\"歌單\":\"歌单\",\"Listas\":\"歌单\",\"Please check your internet connection.\":\"请检查网络连接。\",\"请检查网络连接。\":\"请检查网络连接。\",\"請檢查網路連線。\":\"请检查网络连接。\",\"Comprueba tu conexión a internet.\":\"请检查网络连接。\",\"Please wait...\":\"请稍候…\",\"请稍候…\":\"请稍候…\",\"請稍候…\":\"请稍候…\",\"Espera, por favor…\":\"请稍候…\",\"Preview Volume\":\"预览音量\",\"预览音量\":\"预览音量\",\"預覽音量\":\"预览音量\",\"Volumen de preescucha\":\"预览音量\",\"Quantize\":\"量化\",\"量化\":\"量化\",\"Cuantización\":\"量化\",\"RESET\":\"重置\",\"重置\":\"重置\",\"重設\":\"重置\",\"RESTABLECER\":\"重置\",\"Read-only\":\"只读\",\"只读\":\"只读\",\"唯讀\":\"只读\",\"Solo lectura\":\"只读\",\"Reboot\":\"重启\",\"重启\":\"重启\",\"重新開機\":\"重启\",\"Reiniciar\":\"重启\",\"Record\":\"录音\",\"录音\":\"录音\",\"錄音\":\"录音\",\"Grabar\":\"录音\",\"Recording\":\"录音\",\"Grabación\":\"录音\",\"Recording Gain\":\"录音增益\",\"录音增益\":\"录音增益\",\"錄音增益\":\"录音增益\",\"Ganancia de grabación\":\"录音增益\",\"Reload\":\"重新加载\",\"重新加载\":\"重新加载\",\"重新載入\":\"重新加载\",\"Recargar\":\"重新加载\",\"Remind Later\":\"稍后提醒\",\"稍后提醒\":\"稍后提醒\",\"稍後提醒\":\"稍后提醒\",\"Recordar más tarde\":\"稍后提醒\",\"Reset\":\"重置\",\"Restablecer\":\"重置\",\"Reset Current View\":\"重置当前视图\",\"重置当前视图\":\"重置当前视图\",\"重設目前視圖\":\"重置当前视图\",\"Restablecer vista actual\":\"重置当前视图\",\"Save View\":\"保存视图\",\"保存视图\":\"保存视图\",\"儲存視圖\":\"保存视图\",\"Guardar vista\":\"保存视图\",\"Reset Played Tracks\":\"重置已播放曲目\",\"重置已播放曲目\":\"重置已播放曲目\",\"重設已播放曲目\":\"重置已播放曲目\",\"Restablecer pistas reproducidas\":\"重置已播放曲目\",\"Reset to Defaults\":\"恢复默认\",\"恢复默认\":\"恢复默认\",\"恢復預設\":\"恢复默认\",\"Restablecer predeterminados\":\"恢复默认\",\"Restart\":\"重启\",\"重新啟動\":\"重启\",\"RGB Waveform Creation\":\"生成 RGB 波形\",\"生成 RGB 波形\":\"生成 RGB 波形\",\"產生 RGB 波形\":\"生成 RGB 波形\",\"Creación de forma de onda RGB\":\"生成 RGB 波形\",\"RGB Waveforms and Track Overviews will be built when loading to deck.\":\"RGB 波形和曲目概览会在加载到碟机时生成。\",\"RGB 波形和曲目概览会在加载到碟机时生成。\":\"RGB 波形和曲目概览会在加载到碟机时生成。\",\"RGB 波形和曲目概覽會在載入碟機時產生。\":\"RGB 波形和曲目概览会在加载到碟机时生成。\",\"Las formas de onda RGB y resúmenes de pista se generarán al cargar en el deck.\":\"RGB 波形和曲目概览会在加载到碟机时生成。\",\"SELECT\":\"选择\",\"选择\":\"选择\",\"選擇\":\"选择\",\"SELECCIONAR\":\"选择\",\"Sampler Output\":\"采样器输出\",\"采样器输出\":\"采样器输出\",\"取樣器輸出\":\"采样器输出\",\"Salida del sampler\":\"采样器输出\",\"Sampler Volume\":\"采样器音量\",\"采样器音量\":\"采样器音量\",\"取樣器音量\":\"采样器音量\",\"Volumen del sampler\":\"采样器音量\",\"Saved Loop Behavior\":\"Saved Loop 行为\",\"Saved Loop 行为\":\"Saved Loop 行为\",\"Saved Loop 行為\":\"Saved Loop 行为\",\"Comportamiento de Saved Loop\":\"Saved Loop 行为\",\"Screen Saver Time\":\"屏保时间\",\"屏保时间\":\"屏保时间\",\"螢幕保護時間\":\"屏保时间\",\"Tiempo del salvapantallas\":\"屏保时间\",\"Search\":\"搜索\",\"搜索\":\"搜索\",\"搜尋\":\"搜索\",\"Buscar\":\"搜索\",\"Search All\":\"搜索全部\",\"搜索全部\":\"搜索全部\",\"搜尋全部\":\"搜索全部\",\"Buscar todo\":\"搜索全部\",\"Security\":\"安全\",\"安全\":\"安全\",\"安全性\":\"安全\",\"Seguridad\":\"安全\",\"Select\":\"选择\",\"Seleccionar\":\"选择\",\"Select Wi-Fi network\":\"选择 Wi-Fi 网络\",\"选择 Wi-Fi 网络\":\"选择 Wi-Fi 网络\",\"選擇 Wi-Fi 網路\":\"选择 Wi-Fi 网络\",\"Seleccionar red Wi-Fi\":\"选择 Wi-Fi 网络\",\"Select storage device\":\"选择存储设备\",\"选择存储设备\":\"选择存储设备\",\"選擇儲存裝置\":\"选择存储设备\",\"Seleccionar dispositivo de almacenamiento\":\"选择存储设备\",\"Select your Time Zone\":\"选择时区\",\"选择时区\":\"选择时区\",\"選擇時區\":\"选择时区\",\"Selecciona tu zona horaria\":\"选择时区\",\"Services\":\"服务\",\"服务\":\"服务\",\"服務\":\"服务\",\"Servicios\":\"服务\",\"Set Time Zone Manually\":\"手动设置时区\",\"手动设置时区\":\"手动设置时区\",\"手動設定時區\":\"手动设置时区\",\"Ajustar zona horaria manualmente\":\"手动设置时区\",\"Smart Scratch\":\"智能搓碟\",\"智能搓碟\":\"智能搓碟\",\"智慧刷碟\":\"智能搓碟\",\"Smart Sync\":\"智能同步\",\"智能同步\":\"智能同步\",\"智慧同步\":\"智能同步\",\"Source\":\"来源\",\"来源\":\"来源\",\"來源\":\"来源\",\"Fuente\":\"来源\",\"Standard\":\"标准\",\"标准\":\"标准\",\"標準\":\"标准\",\"Estándar\":\"标准\",\"Start\":\"开始\",\"开始\":\"开始\",\"開始\":\"开始\",\"Iniciar\":\"开始\",\"Statistics\":\"统计\",\"统计\":\"统计\",\"統計\":\"统计\",\"Estadísticas\":\"统计\",\"Status\":\"状态\",\"状态\":\"状态\",\"狀態\":\"状态\",\"Estado\":\"状态\",\"Streaming\":\"流媒体\",\"流媒体\":\"流媒体\",\"串流\":\"流媒体\",\"Sync\":\"同步\",\"同步\":\"同步\",\"Sync Button Action\":\"Sync 按钮动作\",\"Sync 按钮动作\":\"Sync 按钮动作\",\"Sync 按鈕動作\":\"Sync 按钮动作\",\"Acción del botón Sync\":\"Sync 按钮动作\",\"Sync Indicator\":\"同步指示\",\"同步指示\":\"同步指示\",\"Indicador de sincronización\":\"同步指示\",\"Sync Mode\":\"同步模式\",\"同步模式\":\"同步模式\",\"Modo de sincronización\":\"同步模式\",\"Sync Time\":\"同步时间\",\"同步时间\":\"同步时间\",\"同步時間\":\"同步时间\",\"Sincronizar hora\":\"同步时间\",\"System Date\":\"系统日期\",\"系统日期\":\"系统日期\",\"系統日期\":\"系统日期\",\"Fecha del sistema\":\"系统日期\",\"Time Format\":\"时间格式\",\"时间格式\":\"时间格式\",\"時間格式\":\"时间格式\",\"Formato de hora\":\"时间格式\",\"Time Zone\":\"时区\",\"时区\":\"时区\",\"時區\":\"时区\",\"Zona horaria\":\"时区\",\"Time/Date\":\"时间/日期\",\"时间/日期\":\"时间/日期\",\"時間/日期\":\"时间/日期\",\"Hora/Fecha\":\"时间/日期\",\"Touch deck to load playlist\":\"触摸碟机以加载歌单\",\"触摸碟机以加载歌单\":\"触摸碟机以加载歌单\",\"觸控碟機以載入歌單\":\"触摸碟机以加载歌单\",\"Toca el deck para cargar la lista de reproducción\":\"触摸碟机以加载歌单\",\"Track Download Failed\":\"曲目下载失败\",\"曲目下载失败\":\"曲目下载失败\",\"曲目下載失敗\":\"曲目下载失败\",\"Error al descargar la pista\":\"曲目下载失败\",\"Track End Warning\":\"曲目结束提醒\",\"曲目结束提醒\":\"曲目结束提醒\",\"曲目結束提醒\":\"曲目结束提醒\",\"Aviso de fin de pista\":\"曲目结束提醒\",\"Track Not Available\":\"曲目不可用\",\"曲目不可用\":\"曲目不可用\",\"曲目無法使用\":\"曲目不可用\",\"Pista no disponible\":\"曲目不可用\",\"Track Preview\":\"曲目预览\",\"曲目预览\":\"曲目预览\",\"曲目預覽\":\"曲目预览\",\"Preescucha de pista\":\"曲目预览\",\"Track Speed\":\"曲目速度\",\"曲目速度\":\"曲目速度\",\"Velocidad de pista\":\"曲目速度\",\"Track Start Position\":\"曲目起始位置\",\"曲目起始位置\":\"曲目起始位置\",\"Posición de inicio de pista\":\"曲目起始位置\",\"Track Title\":\"曲目标题\",\"曲目标题\":\"曲目标题\",\"曲目標題\":\"曲目标题\",\"Título de pista\":\"曲目标题\",\"Tracklist Waveform\":\"曲目列表波形\",\"曲目列表波形\":\"曲目列表波形\",\"Forma de onda en lista de pistas\":\"曲目列表波形\",\"Tracks\":\"曲目\",\"曲目\":\"曲目\",\"Pistas\":\"曲目\",\"Treble\":\"高音\",\"高音\":\"高音\",\"Agudos\":\"高音\",\"UI Scale\":\"界面缩放\",\"界面缩放\":\"界面缩放\",\"介面縮放\":\"界面缩放\",\"Escala de interfaz\":\"界面缩放\",\"Turntable Mode\":\"唱盘模式\",\"唱盘模式\":\"唱盘模式\",\"唱盤模式\":\"唱盘模式\",\"Modo tocadiscos\":\"唱盘模式\",\"Update\":\"更新\",\"更新\":\"更新\",\"Actualizar\":\"更新\",\"Update FW\":\"更新固件\",\"更新固件\":\"更新固件\",\"更新韌體\":\"更新固件\",\"Actualizar firmware\":\"更新固件\",\"Update Firmware\":\"更新固件\",\"Update Now\":\"立即更新\",\"立即更新\":\"立即更新\",\"Actualizar ahora\":\"立即更新\",\"Now\":\"立即\",\"立即\":\"立即\",\"Ahora\":\"立即\",\"Username\":\"用户名\",\"用户名\":\"用户名\",\"使用者名稱\":\"用户名\",\"Nombre de usuario\":\"用户名\",\"VU Meter Mode\":\"VU 表模式\",\"VU 表模式\":\"VU 表模式\",\"Modo vúmetro\":\"VU 表模式\",\"Waveform Orientation\":\"波形方向\",\"波形方向\":\"波形方向\",\"Orientación de forma de onda\":\"波形方向\",\"Waveform Style\":\"波形样式\",\"波形样式\":\"波形样式\",\"波形樣式\":\"波形样式\",\"Estilo de forma de onda\":\"波形样式\",\"Waveforms\":\"波形\",\"波形\":\"波形\",\"Formas de onda\":\"波形\",\"Wi-Fi Login Error\":\"Wi-Fi 登录错误\",\"Wi-Fi 登录错误\":\"Wi-Fi 登录错误\",\"Wi-Fi 登入錯誤\":\"Wi-Fi 登录错误\",\"Error de inicio de sesión Wi-Fi\":\"Wi-Fi 登录错误\",\"You're running the latest version\":\"已是最新版本\",\"已是最新版本\":\"已是最新版本\",\"Tienes la versión más reciente\":\"已是最新版本\",\"Language\":\"语言\",\"语言\":\"语言\",\"語言\":\"语言\",\"Idioma\":\"语言\",\"My Playlists\":\"我的歌单\",\"我的歌单\":\"我的歌单\",\"我的歌單\":\"我的歌单\",\"Mis listas de reproducción\":\"我的歌单\",\"My Collection\":\"我的收藏\",\"我的收藏\":\"我的收藏\",\"Mi colección\":\"我的收藏\",\"On\":\"开\",\"开\":\"开\",\"開\":\"开\",\"Activado\":\"开\",\"Off\":\"关\",\"关\":\"关\",\"關\":\"关\",\"Desactivado\":\"关\",\"Yes\":\"是\",\"是\":\"是\",\"Sí\":\"是\",\"No\":\"否\",\"否\":\"否\",\"Light\":\"浅色\",\"浅色\":\"浅色\",\"淺色\":\"浅色\",\"Claro\":\"浅色\",\"Dark\":\"深色\",\"深色\":\"深色\",\"Oscuro\":\"深色\",\"Control Center\":\"控制中心\",\"控制中心\":\"控制中心\",\"Centro de control\":\"控制中心\",\"Layout\":\"布局\",\"布局\":\"布局\",\"版面\":\"布局\",\"Disposición\":\"布局\",\"Profile\":\"配置\",\"配置\":\"配置\",\"設定檔\":\"配置\",\"Perfil\":\"配置\",\"Settings\":\"设置\",\"设置\":\"设置\",\"設定\":\"设置\",\"Ajustes\":\"设置\",\"Display\":\"显示\",\"显示\":\"显示\",\"顯示\":\"显示\",\"Pantalla\":\"显示\",\"Library\":\"曲库\",\"Biblioteca\":\"曲库\",\"Playback\":\"播放\",\"播放\":\"播放\",\"Reproducción\":\"播放\",\"Safety\":\"安全\",\"Protección\":\"安全\",\"Performance\":\"演奏\",\"演奏\":\"演奏\",\"Actuación\":\"演奏\",\"Cues/Loops\":\"Cue / Loop\",\"Cue / Loop\":\"Cue / Loop\",\"Cues / Loops\":\"Cue / Loop\",\"Deck Colors\":\"碟机颜色\",\"碟机颜色\":\"碟机颜色\",\"碟機顏色\":\"碟机颜色\",\"Colores de deck\":\"碟机颜色\",\"Theme\":\"主题\",\"主题\":\"主题\",\"主題\":\"主题\",\"Tema\":\"主题\",\"Advanced\":\"高级\",\"高级\":\"高级\",\"進階\":\"高级\",\"Avanzado\":\"高级\",\"Fx\":\"效果\",\"效果\":\"效果\",\"FX\":\"效果\",\"Couldn't load the login code. Tap the code to retry.\":\"没能获取登录二维码，点一下二维码重试。\",\"没能获取登录二维码，点一下二维码重试。\":\"没能获取登录二维码，点一下二维码重试。\",\"沒能取得登入 QR Code，點一下 QR Code 重試。\":\"没能获取登录二维码，点一下二维码重试。\",\"No se pudo cargar el código de inicio de sesión. Toca el código para reintentar.\":\"没能获取登录二维码，点一下二维码重试。\",\"Confirm on your phone\":\"请在手机上确认\",\"请在手机上确认\":\"请在手机上确认\",\"請在手機上確認\":\"请在手机上确认\",\"Confirma en tu teléfono\":\"请在手机上确认\",\"Scan in the NetEase Cloud Music app, not with the camera or WeChat\":\"用网易云音乐 App 的「扫一扫」扫码，不要用相机或微信\",\"用网易云音乐 App 的「扫一扫」扫码，不要用相机或微信\":\"用网易云音乐 App 的「扫一扫」扫码，不要用相机或微信\",\"用網易雲音樂 App 的「掃一掃」掃碼，不要用相機或微信\":\"用网易云音乐 App 的「扫一扫」扫码，不要用相机或微信\",\"Escanea desde la app de NetEase Cloud Music, no con la cámara o WeChat\":\"用网易云音乐 App 的「扫一扫」扫码，不要用相机或微信\",\"Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.\":\"只有一部手机？先用相机拍下这个二维码，再在 App 的「扫一扫」里点「相册」选这张照片。\",\"只有一部手机？先用相机拍下这个二维码，再在 App 的「扫一扫」里点「相册」选这张照片。\":\"只有一部手机？先用相机拍下这个二维码，再在 App 的「扫一扫」里点「相册」选这张照片。\",\"只有一部手機？先用相機拍下這個 QR 碼，再在 App 的「掃一掃」裡點「相簿」選這張照片。\":\"只有一部手机？先用相机拍下这个二维码，再在 App 的「扫一扫」里点「相册」选这张照片。\",\"¿Solo un teléfono? Toma una foto a este código, luego en la app toca Escanear y elige la foto del Álbum.\":\"只有一部手机？先用相机拍下这个二维码，再在 App 的「扫一扫」里点「相册」选这张照片。\",\"Scan with your phone camera. Phone and deck must be on the same network.\":\"请用手机相机扫码。手机和碟机要连同一个 Wi-Fi。\",\"请用手机相机扫码。手机和碟机要连同一个 Wi-Fi。\":\"请用手机相机扫码。手机和碟机要连同一个 Wi-Fi。\",\"請用手機相機掃碼。手機和碟機要連同一個 Wi-Fi。\":\"请用手机相机扫码。手机和碟机要连同一个 Wi-Fi。\",\"Escanea con la cámara de tu teléfono. El teléfono y el deck deben estar en la misma red.\":\"请用手机相机扫码。手机和碟机要连同一个 Wi-Fi。\",\"Not now\":\"暂不登录\",\"暂不登录\":\"暂不登录\",\"暫不登入\":\"暂不登录\",\"Ahora no\":\"暂不登录\",\"Switch account\":\"切换账号\",\"切换账号\":\"切换账号\",\"切換帳號\":\"切换账号\",\"Cambiar de cuenta\":\"切换账号\",\"Scan to log in\":\"扫码登录\",\"扫码登录\":\"扫码登录\",\"掃碼登入\":\"扫码登录\",\"Entrar con QR\":\"扫码登录\",\"Connecting to\":\"正在连接\",\"正在连接\":\"正在连接\",\"正在連接\":\"正在连接\",\"Conectando a\":\"正在连接\",\"Waiting for confirmation\":\"等待确认\",\"等待确认\":\"等待确认\",\"等待確認\":\"等待确认\",\"Esperando confirmación\":\"等待确认\",\"WAITING FOR\":\"正在等待\",\"正在等待\":\"正在等待\",\"ESPERANDO A\":\"正在等待\",\"NetEase Cloud Music\":\"网易云音乐\",\"网易云音乐\":\"网易云音乐\",\"網易雲音樂\":\"网易云音乐\",\"Streaming Quality\":\"流媒体音质\",\"流媒体音质\":\"流媒体音质\",\"串流音質\":\"流媒体音质\",\"Calidad de streaming\":\"流媒体音质\",\"NetEase Download\":\"网易云下载方式\",\"网易云下载方式\":\"网易云下载方式\",\"網易雲下載方式\":\"网易云下载方式\",\"Descarga de NetEase\":\"网易云下载方式\",\"Official\":\"官方直下\",\"官方直下\":\"官方直下\",\"Oficial\":\"官方直下\",\"Deemix First\":\"Deemix 优先\",\"Deemix 优先\":\"Deemix 优先\",\"Deemix 優先\":\"Deemix 优先\",\"Deemix primero\":\"Deemix 优先\",\"Scan with your phone camera.\":\"用手机相机扫码\",\"用手机相机扫码\":\"用手机相机扫码\",\"用手機相機掃碼\":\"用手机相机扫码\",\"Escanea con la cámara de tu teléfono.\":\"用手机相机扫码\",\"Low\":\"低\",\"低\":\"低\",\"Baja\":\"低\",\"High\":\"高\",\"高\":\"高\",\"Alta\":\"高\",\"Max\":\"最高\",\"最高\":\"最高\",\"Máxima\":\"最高\",\"OmniSource (Drives in Streaming)\":\"OmniSource（在流媒体中显示 U 盘/SD）\",\"OmniSource（在流媒体中显示 U 盘/SD）\":\"OmniSource（在流媒体中显示 U 盘/SD）\",\"OmniSource（在串流中顯示 USB/SD）\":\"OmniSource（在流媒体中显示 U 盘/SD）\",\"OmniSource (unidades en streaming)\":\"OmniSource（在流媒体中显示 U 盘/SD）\",\"Master Soft Clipper\":\"0dB 防破音软限幅\",\"0dB 防破音软限幅\":\"0dB 防破音软限幅\",\"0dB 防破音軟限幅\":\"0dB 防破音软限幅\",\"Soft Clipper master\":\"0dB 防破音软限幅\",\"Auto-Gain\":\"自动增益\",\"自动增益\":\"自动增益\",\"自動增益\":\"自动增益\",\"Ganancia automática\":\"自动增益\",\"Hi-Fi Output\":\"Hi-Fi 高频补偿输出\",\"Hi-Fi 高频补偿输出\":\"Hi-Fi 高频补偿输出\",\"Hi-Fi 高頻補償輸出\":\"Hi-Fi 高频补偿输出\",\"Salida Hi-Fi\":\"Hi-Fi 高频补偿输出\",\"Pro DJ Link\":\"Pro DJ Link\",\"Remote Load (LAN API)\":\"远程加载（局域网 API）\",\"远程加载（局域网 API）\":\"远程加载（局域网 API）\",\"遠端載入（區域網路 API）\":\"远程加载（局域网 API）\",\"Carga remota (API LAN)\":\"远程加载（局域网 API）\",\"Lossless\":\"无损\",\"无损\":\"无损\",\"無損\":\"无损\",\"Sin pérdidas\":\"无损\",\"Stems\":\"分轨 Stems\",\"分轨 Stems\":\"分轨 Stems\",\"分軌 Stems\":\"分轨 Stems\",\"Checking GitHub…\":\"正在检查 GitHub…\",\"正在检查 GitHub…\":\"正在检查 GitHub…\",\"正在檢查 GitHub…\":\"正在检查 GitHub…\",\"Comprobando GitHub…\":\"正在检查 GitHub…\",\"Updating…\":\"正在更新…\",\"正在更新…\":\"正在更新…\",\"Actualizando…\":\"正在更新…\",\"GitHub unreachable\":\"无法连接 GitHub\",\"无法连接 GitHub\":\"无法连接 GitHub\",\"無法連線 GitHub\":\"无法连接 GitHub\",\"No se puede conectar con GitHub\":\"无法连接 GitHub\",\"New release available:\":\"有新版本：\",\"有新版本：\":\"有新版本：\",\"Nueva versión disponible:\":\"有新版本：\",\"Up to date\":\"已是最新\",\"已是最新\":\"已是最新\",\"Actualizado\":\"已是最新\",\"no release found (no releases yet, or the repository is private)\":\"未找到发布版本（仓库还没有发布，或是私有仓库）\",\"未找到发布版本（仓库还没有发布，或是私有仓库）\":\"未找到发布版本（仓库还没有发布，或是私有仓库）\",\"未找到發佈版本（倉庫尚無發佈，或為私有倉庫）\":\"未找到发布版本（仓库还没有发布，或是私有仓库）\",\"no se encontró ninguna versión (aún no hay versiones o el repositorio es privado)\":\"未找到发布版本（仓库还没有发布，或是私有仓库）\",\"Update Failed\":\"更新失败\",\"更新失败\":\"更新失败\",\"更新失敗\":\"更新失败\",\"Error al actualizar\":\"更新失败\",\"update download failed\":\"更新下载失败\",\"更新下载失败\":\"更新下载失败\",\"更新下載失敗\":\"更新下载失败\",\"error al descargar la actualización\":\"更新下载失败\",\"update download too large\":\"更新文件过大\",\"更新文件过大\":\"更新文件过大\",\"更新檔案過大\":\"更新文件过大\",\"archivo de actualización demasiado grande\":\"更新文件过大\",\"update refused: this release is not signed\":\"已拒绝更新：此版本没有签名\",\"已拒绝更新：此版本没有签名\":\"已拒绝更新：此版本没有签名\",\"已拒絕更新：此版本沒有簽章\":\"已拒绝更新：此版本没有签名\",\"actualización rechazada: esta versión no está firmada\":\"已拒绝更新：此版本没有签名\",\"update refused: the release signature is not valid\":\"已拒绝更新：版本签名无效\",\"已拒绝更新：版本签名无效\":\"已拒绝更新：版本签名无效\",\"已拒絕更新：版本簽章無效\":\"已拒绝更新：版本签名无效\",\"actualización rechazada: la firma de la versión no es válida\":\"已拒绝更新：版本签名无效\",\"update refused: this build has no trusted release key\":\"已拒绝更新：此固件没有内置可信发布密钥\",\"已拒绝更新：此固件没有内置可信发布密钥\":\"已拒绝更新：此固件没有内置可信发布密钥\",\"已拒絕更新：此韌體沒有內建可信發佈金鑰\":\"已拒绝更新：此固件没有内置可信发布密钥\",\"actualización rechazada: esta compilación no tiene clave de lanzamiento de confianza\":\"已拒绝更新：此固件没有内置可信发布密钥\",\"update refused: the file is not in the signed checksum list\":\"已拒绝更新：文件不在已签名的校验清单中\",\"已拒绝更新：文件不在已签名的校验清单中\":\"已拒绝更新：文件不在已签名的校验清单中\",\"已拒絕更新：檔案不在已簽章的校驗清單中\":\"已拒绝更新：文件不在已签名的校验清单中\",\"actualización rechazada: el archivo no está en la lista de sumas de verificación firmada\":\"已拒绝更新：文件不在已签名的校验清单中\",\"update refused: the file does not match the signed checksum\":\"已拒绝更新：文件与已签名的校验值不符\",\"已拒绝更新：文件与已签名的校验值不符\":\"已拒绝更新：文件与已签名的校验值不符\",\"已拒絕更新：檔案與已簽章的校驗值不符\":\"已拒绝更新：文件与已签名的校验值不符\",\"actualización rechazada: el archivo no coincide con la suma de verificación firmada\":\"已拒绝更新：文件与已签名的校验值不符\",\"update refused: this release is not newer than the installed one\":\"已拒绝更新：此版本不比已安装的版本新\",\"已拒绝更新：此版本不比已安装的版本新\":\"已拒绝更新：此版本不比已安装的版本新\",\"已拒絕更新：此版本不比已安裝的版本新\":\"已拒绝更新：此版本不比已安装的版本新\",\"actualización rechazada: esta versión no es más reciente que la instalada\":\"已拒绝更新：此版本不比已安装的版本新\",\"update refused: the signature is for a different release\":\"已拒绝更新：签名属于另一个发布版本\",\"已拒绝更新：签名属于另一个发布版本\":\"已拒绝更新：签名属于另一个发布版本\",\"已拒絕更新：簽章屬於另一個發佈版本\":\"已拒绝更新：签名属于另一个发布版本\",\"actualización rechazada: la firma corresponde a otra versión\":\"已拒绝更新：签名属于另一个发布版本\",\"update refused: not enough free space on the deck\":\"已拒绝更新：碟机剩余空间不足\",\"已拒绝更新：碟机剩余空间不足\":\"已拒绝更新：碟机剩余空间不足\",\"已拒絕更新：碟機剩餘空間不足\":\"已拒绝更新：碟机剩余空间不足\",\"actualización rechazada: no hay suficiente espacio libre en el deck\":\"已拒绝更新：碟机剩余空间不足\",\"Send Anonymous Usage Statistics\":\"发送匿名使用统计\",\"发送匿名使用统计\":\"发送匿名使用统计\",\"傳送匿名使用統計\":\"发送匿名使用统计\",\"Enviar estadísticas de uso anónimas\":\"发送匿名使用统计\",\"Debug Information\":\"调试信息\",\"调试信息\":\"调试信息\",\"除錯資訊\":\"调试信息\",\"Información de depuración\":\"调试信息\",\"Save to Source\":\"保存到来源\",\"保存到来源\":\"保存到来源\",\"儲存到來源\":\"保存到来源\",\"Guardar en fuente\":\"保存到来源\",\"Other Available Updates\":\"其他可用更新\",\"其他可用更新\":\"其他可用更新\",\"Otras actualizaciones disponibles\":\"其他可用更新\",\"No updates available\":\"没有可用更新\",\"没有可用更新\":\"没有可用更新\",\"沒有可用更新\":\"没有可用更新\",\"No hay actualizaciones disponibles\":\"没有可用更新\",\"Screen Brightness\":\"屏幕亮度\",\"屏幕亮度\":\"屏幕亮度\",\"螢幕亮度\":\"屏幕亮度\",\"Brillo de pantalla\":\"屏幕亮度\",\"Screen (Plugged In)\":\"屏幕（接通电源）\",\"屏幕（接通电源）\":\"屏幕（接通电源）\",\"螢幕（接上電源）\":\"屏幕（接通电源）\",\"Pantalla (Conectado a la corriente)\":\"屏幕（接通电源）\",\"Screen (Battery)\":\"屏幕（电池）\",\"屏幕（电池）\":\"屏幕（电池）\",\"螢幕（電池）\":\"屏幕（电池）\",\"Pantalla (Batería)\":\"屏幕（电池）\",\"Checking...\":\"正在检查…\",\"正在检查…\":\"正在检查…\",\"正在檢查…\":\"正在检查…\",\"Comprobando…\":\"正在检查…\",\"Options\":\"选项\",\"选项\":\"选项\",\"選項\":\"选项\",\"Opciones\":\"选项\",\"This will wipe all user settings and passwords from this device and restore it to its factory default configuration. The device will reboot during this process.\":\"这将清除本设备上的所有用户设置和密码，并恢复出厂默认配置。设备会在此过程中重启。\",\"这将清除本设备上的所有用户设置和密码，并恢复出厂默认配置。设备会在此过程中重启。\":\"这将清除本设备上的所有用户设置和密码，并恢复出厂默认配置。设备会在此过程中重启。\",\"這將清除本裝置上的所有使用者設定與密碼，並恢復原廠預設設定。裝置會在此過程中重新啟動。\":\"这将清除本设备上的所有用户设置和密码，并恢复出厂默认配置。设备会在此过程中重启。\",\"Esto borrará todos los ajustes de usuario y contraseñas de este dispositivo y lo restaurará a su configuración predeterminada de fábrica. El dispositivo se reiniciará durante este proceso.\":\"这将清除本设备上的所有用户设置和密码，并恢复出厂默认配置。设备会在此过程中重启。\",\"Version: ${version}\":\"版本：${version}\",\"版本：${version}\":\"版本：${version}\",\"Versión: ${version}\":\"版本：${version}\",\"Prepare\":\"准备\",\"准备\":\"准备\",\"準備\":\"准备\",\"Preparar\":\"准备\",\"The QR code expired.\":\"二维码已过期。\",\"二维码已过期。\":\"二维码已过期。\",\"QR Code 已過期。\":\"二维码已过期。\",\"El código QR ha caducado.\":\"二维码已过期。\",\"Tap for a new QR code\":\"点这里换一个新二维码\",\"点这里换一个新二维码\":\"点这里换一个新二维码\",\"點這裡換一個新 QR Code\":\"点这里换一个新二维码\",\"Toca para obtener un nuevo código QR\":\"点这里换一个新二维码\",\"4-Deck Role\":\"四轨角色\",\"四轨角色\":\"四轨角色\",\"四軌角色\":\"四轨角色\",\"Rol de 4 decks\":\"四轨角色\",\"Auto\":\"自动\",\"自动\":\"自动\",\"自動\":\"自动\",\"Automático\":\"自动\",\"Turn Off\":\"关机\",\"关机\":\"关机\",\"關機\":\"关机\",\"Apagar\":\"关机\",\"Power\":\"电源\",\"电源\":\"电源\",\"電源\":\"电源\",\"Energía\":\"电源\",\"Censor Button Behavior\":\"Censor 键行为\",\"Censor 键行为\":\"Censor 键行为\",\"Censor 鍵行為\":\"Censor 键行为\",\"Comportamiento del botón Censor\":\"Censor 键行为\",\"Silent Cue\":\"静音 Cue\",\"静音 Cue\":\"静音 Cue\",\"靜音 Cue\":\"静音 Cue\",\"Waveform Zoom\":\"波形缩放\",\"波形缩放\":\"波形缩放\",\"波形縮放\":\"波形缩放\",\"Zoom de onda\":\"波形缩放\",\"Open Library\":\"打开曲库\",\"打开曲库\":\"打开曲库\",\"開啟曲庫\":\"打开曲库\",\"Abrir biblioteca\":\"打开曲库\",\"Master Limiter\":\"原厂主输出限幅 (dB)\",\"原厂主输出限幅 (dB)\":\"原厂主输出限幅 (dB)\",\"原廠主輸出限幅 (dB)\":\"原厂主输出限幅 (dB)\",\"Limitador master\":\"原厂主输出限幅 (dB)\",\"Web Console\":\"网页控制台\",\"网页控制台\":\"网页控制台\",\"網頁控制台\":\"网页控制台\",\"Consola web\":\"网页控制台\",\"Access Code\":\"访问码\",\"访问码\":\"访问码\",\"存取碼\":\"访问码\",\"Código de acceso\":\"访问码\",\"Trigger Source\":\"触发来源\",\"触发来源\":\"触发来源\",\"觸發來源\":\"触发来源\",\"Fuente de disparo\":\"触发来源\",\"Fader Echo\":\"推子回音\",\"推子回音\":\"推子回音\",\"推桿回音\":\"推子回音\",\"Fader Echo: Up\":\"推子回音：仅竖推\",\"推子回音：仅竖推\":\"推子回音：仅竖推\",\"推桿回音：僅豎推\":\"推子回音：仅竖推\",\"Fader Echo: subir\":\"推子回音：仅竖推\",\"Fader Echo: All\":\"推子回音：全部\",\"推子回音：全部\":\"推子回音：全部\",\"推桿回音：全部\":\"推子回音：全部\",\"Fader Echo: todos\":\"推子回音：全部\",\"All Faders\":\"全部推子\",\"全部推子\":\"全部推子\",\"全部推桿\":\"全部推子\",\"Todos\":\"全部\",\"Upfader Only\":\"仅竖推\",\"仅竖推\":\"仅竖推\",\"僅豎推\":\"仅竖推\",\"Solo upfader\":\"仅竖推\",\"Upfader\":\"竖推\",\"竖推\":\"竖推\",\"豎推\":\"竖推\",\"All\":\"全部\",\"全部\":\"全部\",\"Pad LED Brightness\":\"打击垫亮度\",\"打击垫亮度\":\"打击垫亮度\",\"打擊墊亮度\":\"打击垫亮度\",\"Brillo LED de pads\":\"打击垫亮度\",\"Dual-Column Browser\":\"双栏浏览\",\"双栏浏览\":\"双栏浏览\",\"雙欄瀏覽\":\"双栏浏览\",\"Navegador de dos columnas\":\"双栏浏览\",\"Beat Jump Pad Bank\":\"节拍跳跃打击垫\",\"节拍跳跃打击垫\":\"节拍跳跃打击垫\",\"節拍跳躍打擊墊\":\"节拍跳跃打击垫\",\"Banco de pads Beat Jump\":\"节拍跳跃打击垫\",\"Swap Loop / Beat Jump\":\"互换循环 / 节拍跳跃\",\"互换循环 / 节拍跳跃\":\"互换循环 / 节拍跳跃\",\"互換循環 / 節拍跳躍\":\"互换循环 / 节拍跳跃\",\"Intercambiar Loop / Beat Jump\":\"互换循环 / 节拍跳跃\",\"Reverse Jog Wheel\":\"反转转盘方向\",\"反转转盘方向\":\"反转转盘方向\",\"反轉轉盤方向\":\"反转转盘方向\",\"Invertir rueda jog\":\"反转转盘方向\",\"Reverse Left Jog Wheel\":\"反转左侧转盘方向\",\"反转左侧转盘方向\":\"反转左侧转盘方向\",\"反轉左側轉盤方向\":\"反转左侧转盘方向\",\"Invertir rueda jog izquierda\":\"反转左侧转盘方向\",\"Reverse Right Jog Wheel\":\"反转右侧转盘方向\",\"反转右侧转盘方向\":\"反转右侧转盘方向\",\"反轉右側轉盤方向\":\"反转右侧转盘方向\",\"Invertir rueda jog derecha\":\"反转右侧转盘方向\",\"Sync Guard Tolerance\":\"同步保护容差\",\"同步保护容差\":\"同步保护容差\",\"同步保護容差\":\"同步保护容差\",\"Tolerancia de Sync Guard\":\"同步保护容差\",\"Restore BPM on Sync Off\":\"关闭 Sync 时恢复原 BPM\",\"关闭 Sync 时恢复原 BPM\":\"关闭 Sync 时恢复原 BPM\",\"關閉 Sync 時還原原 BPM\":\"关闭 Sync 时恢复原 BPM\",\"Restaurar BPM al apagar Sync\":\"关闭 Sync 时恢复原 BPM\",\"Stems EQ\":\"分轨 EQ\",\"分轨 EQ\":\"分轨 EQ\",\"分軌 EQ\":\"分轨 EQ\",\"Stems EQ Mode\":\"分轨 EQ 模式\",\"分轨 EQ 模式\":\"分轨 EQ 模式\",\"分軌 EQ 模式\":\"分轨 EQ 模式\",\"Modo Stems EQ\":\"分轨 EQ 模式\",\"Color FX Style\":\"先锋风格效果 (Color FX)\",\"先锋风格效果 (Color FX)\":\"先锋风格效果 (Color FX)\",\"先鋒風格效果 (Color FX)\":\"先锋风格效果 (Color FX)\",\"Estilo Color FX\":\"先锋风格效果 (Color FX)\",\"Spiral\":\"Spiral\",\"Pitch Echo\":\"Pitch Echo\",\"Slip Roll\":\"Slip Roll\",\"Dub Echo\":\"Dub Echo\",\"Space\":\"Space\",\"ENGINEX VIEW PRESET\":\"ENGINEX 视图预设\",\"ENGINEX 视图预设\":\"ENGINEX 视图预设\",\"ENGINEX 視圖預設\":\"ENGINEX 视图预设\",\"PREAJUSTE DE VISTA ENGINEX\":\"ENGINEX 视图预设\",\"Stems LAN renderer online:\":\"局域网分轨主机在线：\",\"局域网分轨主机在线：\":\"局域网分轨主机在线：\",\"區域網路分軌主機在線：\":\"局域网分轨主机在线：\",\"Renderizador LAN de Stems en línea:\":\"局域网分轨主机在线：\",\"Stems LAN renderer offline:\":\"局域网分轨主机离线：\",\"局域网分轨主机离线：\":\"局域网分轨主机离线：\",\"區域網路分軌主機離線：\":\"局域网分轨主机离线：\",\"Renderizador LAN de Stems desconectado:\":\"局域网分轨主机离线：\",\"On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.\":\"本机分轨（基础音质）。如需高音质分轨，请在同一局域网的电脑上运行 EngineX Stems 服务。\",\"本机分轨（基础音质）。如需高音质分轨，请在同一局域网的电脑上运行 EngineX Stems 服务。\":\"本机分轨（基础音质）。如需高音质分轨，请在同一局域网的电脑上运行 EngineX Stems 服务。\",\"本機分軌（基礎音質）。如需高音質分軌，請在同一區域網路的電腦上執行 EngineX Stems 服務。\":\"本机分轨（基础音质）。如需高音质分轨，请在同一局域网的电脑上运行 EngineX Stems 服务。\",\"Stems en el deck (calidad básica). Para mayor calidad, ejecuta EngineX Stems en un ordenador de la misma red.\":\"本机分轨（基础音质）。如需高音质分轨，请在同一局域网的电脑上运行 EngineX Stems 服务。\",\"High-quality stems:\":\"高音质分轨：\",\"高音质分轨：\":\"高音质分轨：\",\"高音質分軌：\":\"高音质分轨：\",\"Stems de alta calidad:\":\"高音质分轨：\",\"On-deck stems (basic quality): %1 only offers hpss, which is not used.\":\"本机分轨（基础音质）：%1 只提供 hpss，不会使用。\",\"本机分轨（基础音质）：%1 只提供 hpss，不会使用。\":\"本机分轨（基础音质）：%1 只提供 hpss，不会使用。\",\"本機分軌（基礎音質）：%1 只提供 hpss，不會使用。\":\"本机分轨（基础音质）：%1 只提供 hpss，不会使用。\",\"Stems en el deck (calidad básica): %1 solo ofrece hpss, que no se utiliza.\":\"本机分轨（基础音质）：%1 只提供 hpss，不会使用。\",\"For high-quality stems, that computer needs the htdemucs model.\":\"如需高音质分轨，该电脑需要安装 htdemucs 模型。\",\"如需高音质分轨，该电脑需要安装 htdemucs 模型。\":\"如需高音质分轨，该电脑需要安装 htdemucs 模型。\",\"如需高音質分軌，該電腦需要安裝 htdemucs 模型。\":\"如需高音质分轨，该电脑需要安装 htdemucs 模型。\",\"Para stems de alta calidad, ese ordenador necesita el modelo htdemucs.\":\"如需高音质分轨，该电脑需要安装 htdemucs 模型。\",\"~%1 min\":\"约 %1 分钟\",\"约 %1 分钟\":\"约 %1 分钟\",\"約 %1 分鐘\":\"约 %1 分钟\",\"<1 min\":\"不到 1 分钟\",\"不到 1 分钟\":\"不到 1 分钟\",\"不到 1 分鐘\":\"不到 1 分钟\",\"Both decks are playing. Free one deck, then tap Stems again\":\"两台都在播放，空出一台再点 Stems\",\"两台都在播放，空出一台再点 Stems\":\"两台都在播放，空出一台再点 Stems\",\"兩台都在播放，空出一台再點 Stems\":\"两台都在播放，空出一台再点 Stems\",\"Los dos decks están sonando. Libera uno y vuelve a pulsar Stems\":\"两台都在播放，空出一台再点 Stems\",\"All decks are playing. Free one deck, then tap Stems again\":\"所有碟机都在播放，空出一台再点 Stems\",\"所有碟机都在播放，空出一台再点 Stems\":\"所有碟机都在播放，空出一台再点 Stems\",\"所有碟機都在播放，空出一台再點 Stems\":\"所有碟机都在播放，空出一台再点 Stems\",\"Todos los decks están sonando. Libera uno y vuelve a pulsar Stems\":\"所有碟机都在播放，空出一台再点 Stems\",\"Download failed\":\"下载失败\",\"下载失败\":\"下载失败\",\"下載失敗\":\"下载失败\",\"Descarga fallida\":\"下载失败\",\"Stem\":\"分轨 Stems\",\"Separar\":\"分轨 Stems\",\"Cue Countdown\":\"热标拍数倒数\",\"热标拍数倒数\":\"热标拍数倒数\",\"熱標拍數倒數\":\"热标拍数倒数\",\"Cuenta atrás de Cue\":\"热标拍数倒数\",\"Mixer Menu\":\"混音台菜单\",\"混音台菜单\":\"混音台菜单\",\"混音器選單\":\"混音台菜单\",\"Menú del mezclador\":\"混音台菜单\",\"Mixer Settings\":\"混音台设置\",\"混音台设置\":\"混音台设置\",\"混音器設定\":\"混音台设置\",\"Ajustes del mezclador\":\"混音台设置\",\"Channels\":\"通道\",\"通道\":\"通道\",\"Canales\":\"通道\",\"Input\":\"输入\",\"输入\":\"输入\",\"輸入\":\"输入\",\"Entrada\":\"输入\",\"Player\":\"碟机\",\"Reproductor\":\"碟机\",\"Line In\":\"线路输入\",\"线路输入\":\"线路输入\",\"線路輸入\":\"线路输入\",\"Entrada de línea\":\"线路输入\",\"Engine\":\"Engine\",\"Shadow Deck Mode\":\"影子轨模式\",\"影子轨模式\":\"影子轨模式\",\"影子軌模式\":\"影子轨模式\",\"Modo Shadow Deck\":\"影子轨模式\",\"Auto: copyable tracks load locally like a local deck; uncopyable CDJ tracks show CDJ waveforms\":\"自动：对端曲目可拷贝时由本机加载（同本机显示）；无法拷贝时显示 CDJ 波形\",\"自动：对端曲目可拷贝时由本机加载（同本机显示）；无法拷贝时显示 CDJ 波形\":\"自动：对端曲目可拷贝时由本机加载（同本机显示）；无法拷贝时显示 CDJ 波形\",\"自動：對端曲目可複製時由本機載入（同本機顯示）；無法複製時顯示 CDJ 波形\":\"自动：对端曲目可拷贝时由本机加载（同本机显示）；无法拷贝时显示 CDJ 波形\",\"Auto: las pistas que se pueden copiar se cargan como en un deck local; las de CDJ que no se pueden copiar muestran la forma de onda del CDJ\":\"自动：对端曲目可拷贝时由本机加载（同本机显示）；无法拷贝时显示 CDJ 波形\",\"All Engine Mode: Engine loads every source and shows it exactly like a local deck\":\"全部 Engine 模式：所有对端曲目均由本机加载，与本机显示一模一样\",\"全部 Engine 模式：所有对端曲目均由本机加载，与本机显示一模一样\":\"全部 Engine 模式：所有对端曲目均由本机加载，与本机显示一模一样\",\"全部 Engine 模式：所有對端曲目均由本機載入，與本機顯示一模一樣\":\"全部 Engine 模式：所有对端曲目均由本机加载，与本机显示一模一样\",\"Modo todo Engine: Engine carga todas las fuentes y las muestra igual que un deck local\":\"全部 Engine 模式：所有对端曲目均由本机加载，与本机显示一模一样\",\"All CDJ Mode: no track is loaded for any source (CDJ / Pro DJ Link view)\":\"全部 CDJ 模式：不加载对端音频，一律显示 CDJ 式波形\",\"全部 CDJ 模式：不加载对端音频，一律显示 CDJ 式波形\":\"全部 CDJ 模式：不加载对端音频，一律显示 CDJ 式波形\",\"全部 CDJ 模式：不載入對端音訊，一律顯示 CDJ 式波形\":\"全部 CDJ 模式：不加载对端音频，一律显示 CDJ 式波形\",\"Modo todo CDJ: no se carga ninguna pista de ninguna fuente (vista CDJ / Pro DJ Link)\":\"全部 CDJ 模式：不加载对端音频，一律显示 CDJ 式波形\",\"All Engine Mode\":\"全部 Engine 模式\",\"全部 Engine 模式\":\"全部 Engine 模式\",\"Modo todo Engine\":\"全部 Engine 模式\",\"All CDJ Mode\":\"全部 CDJ 模式\",\"全部 CDJ 模式\":\"全部 CDJ 模式\",\"Modo todo CDJ\":\"全部 CDJ 模式\",\"All Engine Mode: no CDJ waveform on Line In\":\"全部 Engine 模式下 Line In 不显示 CDJ 波形\",\"全部 Engine 模式下 Line In 不显示 CDJ 波形\":\"全部 Engine 模式下 Line In 不显示 CDJ 波形\",\"全部 Engine 模式下 Line In 不顯示 CDJ 波形\":\"全部 Engine 模式下 Line In 不显示 CDJ 波形\",\"Modo todo Engine: sin forma de onda de CDJ en la entrada de línea\":\"全部 Engine 模式下 Line In 不显示 CDJ 波形\",\"Downloading\":\"正在下载\",\"Descargando\":\"正在下载\",\"Loading\":\"正在加载\",\"正在加载\":\"正在加载\",\"正在載入\":\"正在加载\",\"Cargando\":\"正在加载\",\"Waiting for source analysis\":\"等待源碟机分析波形\",\"等待源碟机分析波形\":\"等待源碟机分析波形\",\"等待來源碟機分析波形\":\"等待源碟机分析波形\",\"Esperando el análisis de la fuente\":\"等待源碟机分析波形\",\"Failed to open file within appropriate time.\":\"未能在规定时间内打开文件。\",\"未能在规定时间内打开文件。\":\"未能在规定时间内打开文件。\",\"未能在規定時間內開啟檔案。\":\"未能在规定时间内打开文件。\",\"No se pudo abrir el archivo a tiempo.\":\"未能在规定时间内打开文件。\",\"Could not load via network.\":\"无法通过网络加载。\",\"无法通过网络加载。\":\"无法通过网络加载。\",\"無法透過網路載入。\":\"无法通过网络加载。\",\"No se pudo cargar por la red.\":\"无法通过网络加载。\",\"Retrying…\":\"正在重试…\",\"正在重试…\":\"正在重试…\",\"正在重試…\":\"正在重试…\",\"Reintentando…\":\"正在重试…\",\"Streaming: no file to copy from CDJ.\":\"流媒体：CDJ 无文件可拷贝。\",\"流媒体：CDJ 无文件可拷贝。\":\"流媒体：CDJ 无文件可拷贝。\",\"串流：CDJ 無檔案可複製。\":\"流媒体：CDJ 无文件可拷贝。\",\"Streaming: no hay archivo que copiar del CDJ.\":\"流媒体：CDJ 无文件可拷贝。\",\"rekordbox Link: no file to copy from CDJ.\":\"rekordbox Link：CDJ 无文件可拷贝。\",\"rekordbox Link：CDJ 无文件可拷贝。\":\"rekordbox Link：CDJ 无文件可拷贝。\",\"rekordbox Link：CDJ 無檔案可複製。\":\"rekordbox Link：CDJ 无文件可拷贝。\",\"rekordbox Link: no hay archivo que copiar del CDJ.\":\"rekordbox Link：CDJ 无文件可拷贝。\",\"CD or 2nd USB: no file to copy from CDJ.\":\"CD 或第二 USB：CDJ 无文件可拷贝。\",\"CD 或第二 USB：CDJ 无文件可拷贝。\":\"CD 或第二 USB：CDJ 无文件可拷贝。\",\"CD 或第二 USB：CDJ 無檔案可複製。\":\"CD 或第二 USB：CDJ 无文件可拷贝。\",\"CD o 2.º USB: no hay archivo que copiar del CDJ.\":\"CD 或第二 USB：CDJ 无文件可拷贝。\",\"Restart Engine to apply? Playback will stop.\":\"需要重启 Engine，播放会中断。\",\"需要重启 Engine，播放会中断。\":\"需要重启 Engine，播放会中断。\",\"需要重新啟動 Engine，播放會中斷。\":\"需要重启 Engine，播放会中断。\",\"¿Reiniciar Engine para aplicarlo? La reproducción se detendrá.\":\"需要重启 Engine，播放会中断。\",\"PERFORMANCE LAYOUT\":\"演出布局\",\"演出布局\":\"演出布局\",\"演出配置\":\"演出布局\",\"DISPOSICIÓN DE ACTUACIÓN\":\"演出布局\",\"DECK BEHAVIOR\":\"碟机行为\",\"碟机行为\":\"碟机行为\",\"碟機行為\":\"碟机行为\",\"COMPORTAMIENTO DEL DECK\":\"碟机行为\",\"Deck Type\":\"碟机视图\",\"碟机视图\":\"碟机视图\",\"碟機視圖\":\"碟机视图\",\"Tipo de deck\":\"碟机视图\",\"Deck Layout\":\"碟机排列\",\"碟机排列\":\"碟机排列\",\"碟機排列\":\"碟机排列\",\"Disposición de decks\":\"碟机排列\",\"Performance Library\":\"同屏曲库\",\"同屏曲库\":\"同屏曲库\",\"同屏曲庫\":\"同屏曲库\",\"Biblioteca de actuación\":\"同屏曲库\",\"Main FX\":\"主效果栏\",\"主效果栏\":\"主效果栏\",\"主效果欄\":\"主效果栏\",\"FX principales\":\"主效果栏\",\"Pitch Bend → Beat Jump\":\"Pitch Bend 按键改为 Beat Jump\",\"Pitch Bend 按键改为 Beat Jump\":\"Pitch Bend 按键改为 Beat Jump\",\"Pitch Bend 按鍵改為 Beat Jump\":\"Pitch Bend 按键改为 Beat Jump\",\"FX Slot 1\":\"FX 槽位 1\",\"FX 槽位 1\":\"FX 槽位 1\",\"Ranura FX 1\":\"FX 槽位 1\",\"FX Slot 2\":\"FX 槽位 2\",\"FX 槽位 2\":\"FX 槽位 2\",\"Ranura FX 2\":\"FX 槽位 2\",\"FX Slot 3\":\"FX 槽位 3\",\"FX 槽位 3\":\"FX 槽位 3\",\"Ranura FX 3\":\"FX 槽位 3\",\"FX Slot 4\":\"FX 槽位 4\",\"FX 槽位 4\":\"FX 槽位 4\",\"Ranura FX 4\":\"FX 槽位 4\",\"Enable for Dual Deck\":\"启用双层播放\",\"启用双层播放\":\"启用双层播放\",\"啟用雙層播放\":\"启用双层播放\",\"Activar para doble deck\":\"启用双层播放\",\"Deck Swap\":\"左右层互换\",\"左右层互换\":\"左右层互换\",\"左右層互換\":\"左右层互换\",\"Intercambio de decks\":\"左右层互换\",\"X Fader\":\"交叉推子\",\"交叉推子\":\"交叉推子\",\"交叉推桿\":\"交叉推子\",\"X-Fader\":\"交叉推子\",\"X Fader Contour\":\"交叉推子曲线\",\"交叉推子曲线\":\"交叉推子曲线\",\"交叉推桿曲線\":\"交叉推子曲线\",\"Curva del crossfader\":\"交叉推子曲线\",\"Stop Time\":\"停盘时间\",\"停盘时间\":\"停盘时间\",\"停盤時間\":\"停盘时间\",\"Tiempo de parada\":\"停盘时间\",\"FAST\":\"快\",\"快\":\"快\",\"RÁPIDO\":\"快\",\"SLOW\":\"慢\",\"慢\":\"慢\",\"LENTO\":\"慢\",\"Split Cue\":\"分离监听\",\"分离监听\":\"分离监听\",\"分離監聽\":\"分离监听\",\"Cue dividido\":\"分离监听\",\"Software FX\":\"软件效果\",\"软件效果\":\"软件效果\",\"軟體效果\":\"软件效果\",\"FX de software\":\"软件效果\",\"Open Recording\":\"打开录音\",\"打开录音\":\"打开录音\",\"開啟錄音\":\"打开录音\",\"Abrir grabación\":\"打开录音\",\"Mic\":\"麦克风\",\"麦克风\":\"麦克风\",\"麥克風\":\"麦克风\",\"Mic / Aux\":\"麦克风 / Aux\",\"麦克风 / Aux\":\"麦克风 / Aux\",\"麥克風 / Aux\":\"麦克风 / Aux\",\"Cue/Loop Quantization\":\"Cue/Loop 量化精度\",\"Cue/Loop 量化精度\":\"Cue/Loop 量化精度\",\"Cuantización de Cue/Loop\":\"Cue/Loop 量化精度\",\"Link Beat Jump / Loop Size Controls\":\"联动节拍跳跃与 Loop 长度\",\"联动节拍跳跃与 Loop 长度\":\"联动节拍跳跃与 Loop 长度\",\"連動節拍跳躍與 Loop 長度\":\"联动节拍跳跃与 Loop 长度\",\"Vincular controles de Beat Jump / tamaño de loop\":\"联动节拍跳跃与 Loop 长度\",\"Smart Loops\":\"智能 Loop\",\"智能 Loop\":\"智能 Loop\",\"智慧 Loop\":\"智能 Loop\",\"Loops inteligentes\":\"智能 Loop\",\"Move Cue to Loop In\":\"Cue 移至 Loop 起点\",\"Cue 移至 Loop 起点\":\"Cue 移至 Loop 起点\",\"Cue 移至 Loop 起點\":\"Cue 移至 Loop 起点\",\"Mover Cue al Loop In\":\"Cue 移至 Loop 起点\",\"Hot Cue Countdown\":\"热标拍数倒数\",\"Cuenta atrás de Hot Cue\":\"热标拍数倒数\",\"Collection Browse Behavior\":\"曲库浏览方式\",\"曲库浏览方式\":\"曲库浏览方式\",\"曲庫瀏覽方式\":\"曲库浏览方式\",\"Comportamiento al explorar la colección\":\"曲库浏览方式\",\"Track Overview Style\":\"曲目概览样式\",\"曲目概览样式\":\"曲目概览样式\",\"曲目概覽樣式\":\"曲目概览样式\",\"Estilo del resumen de pista\":\"曲目概览样式\",\"Stems List\":\"Stems 分轨列表\",\"Stems 分轨列表\":\"Stems 分轨列表\",\"Stems 分軌列表\":\"Stems 分轨列表\",\"Lista de Stems\":\"Stems 分轨列表\",\"Contour\":\"交叉推子曲线\",\"Curva\":\"交叉推子曲线\",\"X-Fader Cut In Length Left\":\"交叉推子左侧切入行程\",\"交叉推子左侧切入行程\":\"交叉推子左侧切入行程\",\"交叉推桿左側切入行程\":\"交叉推子左侧切入行程\",\"Corte del crossfader izquierdo\":\"交叉推子左侧切入行程\",\"X-Fader Cut In Length Right\":\"交叉推子右侧切入行程\",\"交叉推子右侧切入行程\":\"交叉推子右侧切入行程\",\"交叉推桿右側切入行程\":\"交叉推子右侧切入行程\",\"Corte del crossfader derecho\":\"交叉推子右侧切入行程\",\"EQ Type\":\"均衡器类型\",\"均衡器类型\":\"均衡器类型\",\"等化器類型\":\"均衡器类型\",\"Tipo de EQ\":\"均衡器类型\",\"ISO EQ Low Xover\":\"ISO 低频分频点\",\"ISO 低频分频点\":\"ISO 低频分频点\",\"ISO 低頻分頻點\":\"ISO 低频分频点\",\"Corte bajo del EQ ISO\":\"ISO 低频分频点\",\"ISO EQ High Xover\":\"ISO 高频分频点\",\"ISO 高频分频点\":\"ISO 高频分频点\",\"ISO 高頻分頻點\":\"ISO 高频分频点\",\"Corte alto del EQ ISO\":\"ISO 高频分频点\",\"Filter Resonance\":\"滤波器谐振\",\"滤波器谐振\":\"滤波器谐振\",\"濾波器諧振\":\"滤波器谐振\",\"Resonancia del filtro\":\"滤波器谐振\",\"Filter Extreme Type\":\"滤波极值行为\",\"滤波极值行为\":\"滤波极值行为\",\"濾波極值行為\":\"滤波极值行为\",\"Tipo de extremo del filtro\":\"滤波极值行为\",\"Aux EQ\":\"Aux 均衡器\",\"Aux 均衡器\":\"Aux 均衡器\",\"Aux 等化器\":\"Aux 均衡器\",\"EQ de Aux\":\"Aux 均衡器\",\"Smart Headphone Cue\":\"智能耳机监听\",\"智能耳机监听\":\"智能耳机监听\",\"智慧耳機監聽\":\"智能耳机监听\",\"Cue de auriculares inteligente\":\"智能耳机监听\",\"Split Cue Output\":\"分离监听输出\",\"分离监听输出\":\"分离监听输出\",\"分離監聽輸出\":\"分离监听输出\",\"Salida de Cue dividido\":\"分离监听输出\",\"Sum Main Out to Mono\":\"主输出合并单声道\",\"主输出合并单声道\":\"主输出合并单声道\",\"主輸出合併單聲道\":\"主输出合并单声道\",\"Salida master en mono\":\"主输出合并单声道\",\"BPM Effects\":\"节拍效果 (BPM FX)\",\"节拍效果 (BPM FX)\":\"节拍效果 (BPM FX)\",\"節拍效果 (BPM FX)\":\"节拍效果 (BPM FX)\",\"Efectos BPM\":\"节拍效果 (BPM FX)\",\"Effect Select Behavior\":\"效果切换行为\",\"效果切换行为\":\"效果切换行为\",\"效果切換行為\":\"效果切换行为\",\"Comportamiento al elegir efecto\":\"效果切换行为\",\"Mirror Favorite FX Banks\":\"镜像常用效果组\",\"镜像常用效果组\":\"镜像常用效果组\",\"鏡像常用效果組\":\"镜像常用效果组\",\"Reflejar bancos de FX favoritos\":\"镜像常用效果组\",\"Sweep Effects\":\"滤波效果 (Sweep FX)\",\"滤波效果 (Sweep FX)\":\"滤波效果 (Sweep FX)\",\"濾波效果 (Sweep FX)\":\"滤波效果 (Sweep FX)\",\"Efectos de barrido\":\"滤波效果 (Sweep FX)\",\"FX Noise Volume\":\"Noise 效果音量\",\"Noise 效果音量\":\"Noise 效果音量\",\"Volumen del ruido de FX\":\"Noise 效果音量\",\"Fader Effects\":\"推子效果 (Fader FX)\",\"推子效果 (Fader FX)\":\"推子效果 (Fader FX)\",\"推桿效果 (Fader FX)\":\"推子效果 (Fader FX)\",\"Efectos de fader\":\"推子效果 (Fader FX)\",\"Disarm After Trigger\":\"触发后自动解除\",\"触发后自动解除\":\"触发后自动解除\",\"觸發後自動解除\":\"触发后自动解除\",\"Desarmar tras disparar\":\"触发后自动解除\",\"Reset Effects to Default Settings\":\"恢复效果默认设置\",\"恢复效果默认设置\":\"恢复效果默认设置\",\"恢復效果預設設定\":\"恢复效果默认设置\",\"Restablecer efectos a valores predeterminados\":\"恢复效果默认设置\",\"Jump −\":\"跳拍 −\",\"跳拍 −\":\"跳拍 −\",\"Salto −\":\"跳拍 −\",\"Jump +\":\"跳拍 +\",\"跳拍 +\":\"跳拍 +\",\"Salto +\":\"跳拍 +\",\"Sweep FX\":\"滤波效果\",\"滤波效果\":\"滤波效果\",\"濾波效果\":\"滤波效果\",\"FX de barrido\":\"滤波效果\",\"Resonance\":\"谐振\",\"谐振\":\"谐振\",\"諧振\":\"谐振\",\"Resonancia\":\"谐振\",\"PX Delay Time Mode\":\"先锋效果延时模式 (PX)\",\"先锋效果延时模式 (PX)\":\"先锋效果延时模式 (PX)\",\"先鋒效果延遲模式 (PX)\":\"先锋效果延时模式 (PX)\",\"Modo de tiempo de delay PX\":\"先锋效果延时模式 (PX)\",\"PX Delay Time (ms)\":\"先锋效果延时 (ms)\",\"先锋效果延时 (ms)\":\"先锋效果延时 (ms)\",\"先鋒效果延遲 (ms)\":\"先锋效果延时 (ms)\",\"Tiempo de delay PX (ms)\":\"先锋效果延时 (ms)\",\"Spiral / Pitch Echo / Dub Echo only; stock Beat FX stay in beats\":\"仅作用于 Spiral / Pitch Echo / Dub Echo；原厂效果仍按节拍同步\",\"仅作用于 Spiral / Pitch Echo / Dub Echo；原厂效果仍按节拍同步\":\"仅作用于 Spiral / Pitch Echo / Dub Echo；原厂效果仍按节拍同步\",\"僅作用於 Spiral / Pitch Echo / Dub Echo；原廠效果仍依節拍同步\":\"仅作用于 Spiral / Pitch Echo / Dub Echo；原厂效果仍按节拍同步\",\"Solo Spiral / Pitch Echo / Dub Echo; los Beat FX originales siguen en beats\":\"仅作用于 Spiral / Pitch Echo / Dub Echo；原厂效果仍按节拍同步\",\"Default (Off)\":\"默认（关闭）\",\"默认（关闭）\":\"默认（关闭）\",\"預設（關閉）\":\"默认（关闭）\",\"Predeterminado (desactivado)\":\"默认（关闭）\",\"Milliseconds (ms)\":\"毫秒（ms）\",\"毫秒（ms）\":\"毫秒（ms）\",\"Milisegundos\":\"毫秒（ms）\",\"Time (ms)\":\"时间（ms）\",\"时间（ms）\":\"时间（ms）\",\"時間（ms）\":\"时间（ms）\",\"Tiempo (ms)\":\"时间（ms）\",\"OFFLINE · \":\"离线 · \",\"离线 · \":\"离线 · \",\"離線 · \":\"离线 · \",\"SIN CONEXIÓN · \":\"离线 · \",\"REMOTE\":\"仅曲目信息\",\"仅曲目信息\":\"仅曲目信息\",\"僅曲目資訊\":\"仅曲目信息\",\"REMOTO\":\"仅曲目信息\",\"OVERVIEW\":\"概览波形\",\"概览波形\":\"概览波形\",\"概覽波形\":\"概览波形\",\"RESUMEN\":\"概览波形\",\"Loading…\":\"正在加载…\",\"Layer A\":\"Layer A\",\"Layer B\":\"Layer B\",\"Deck 3/4\":\"碟机 3/4\",\"碟机 3/4\":\"碟机 3/4\",\"碟機 3/4\":\"碟机 3/4\",\"DECK \":\"碟机 \",\"碟机 \":\"碟机 \",\"碟機 \":\"碟机 \",\"PLAYER \":\"碟机 \",\"REPRODUCTOR \":\"碟机 \",\"ENGINE CONNECT\":\"ENGINE CONNECT\",\"CHANNEL ASSIGNMENT\":\"通道分配\",\"通道分配\":\"通道分配\",\"ASIGNACIÓN DE CANALES\":\"通道分配\",\"None\":\"无\",\"无\":\"无\",\"無\":\"无\",\"Ninguno\":\"无\",\"MUTE\":\"静音\",\"静音\":\"静音\",\"靜音\":\"静音\",\"LATCH\":\"锁定\",\"锁定\":\"锁定\",\"鎖定\":\"锁定\",\"Extreme Type\":\"滤波极值行为\",\"Tipo de extremo\":\"滤波极值行为\",\"Volume\":\"音量\",\"音量\":\"音量\",\"Volumen\":\"音量\",\"Crossfader\":\"交叉推子\",\"Crossfader Reverse\":\"反转交叉推子\",\"反转交叉推子\":\"反转交叉推子\",\"反轉交叉推桿\":\"反转交叉推子\",\"Invertir crossfader\":\"反转交叉推子\",\"Microphone\":\"麦克风\",\"Micrófono\":\"麦克风\",\"Output\":\"输出\",\"输出\":\"输出\",\"輸出\":\"输出\",\"Salida\":\"输出\",\"Computer\":\"电脑\",\"电脑\":\"电脑\",\"電腦\":\"电脑\",\"Ordenador\":\"电脑\",\"Crossfader Assign\":\"交叉推子分配\",\"交叉推子分配\":\"交叉推子分配\",\"交叉推桿分配\":\"交叉推子分配\",\"Asignación al crossfader\":\"交叉推子分配\",\"FX Assign\":\"效果器分配\",\"效果器分配\":\"效果器分配\",\"Asignación de FX\":\"效果器分配\",\"X-Fader Contour\":\"交叉推子曲线\",\"Fader Start Left\":\"左侧推子启动\",\"左侧推子启动\":\"左侧推子启动\",\"左側推桿啟動\":\"左侧推子启动\",\"Fader Start izquierdo\":\"左侧推子启动\",\"Fader Start Right\":\"右侧推子启动\",\"右侧推子启动\":\"右侧推子启动\",\"右側推桿啟動\":\"右侧推子启动\",\"Fader Start derecho\":\"右侧推子启动\",\"General\":\"常规\",\"常规\":\"常规\",\"一般\":\"常规\",\"Routing\":\"输出路由\",\"输出路由\":\"输出路由\",\"輸出路由\":\"输出路由\",\"Enrutamiento\":\"输出路由\",\"Main VU Meter\":\"主输出电平表\",\"主输出电平表\":\"主输出电平表\",\"主輸出電平表\":\"主输出电平表\",\"Vúmetro master\":\"主输出电平表\",\"Main Output Boost\":\"主输出增益\",\"主输出增益\":\"主输出增益\",\"主輸出增益\":\"主输出增益\",\"Refuerzo de la salida master\":\"主输出增益\",\"Send to Zone Out\":\"发送至副区输出\",\"发送至副区输出\":\"发送至副区输出\",\"傳送至副區輸出\":\"发送至副区输出\",\"Enviar a salida de zona\":\"发送至副区输出\",\"Anti-Feedback\":\"啸叫抑制\",\"啸叫抑制\":\"啸叫抑制\",\"回授抑制\":\"啸叫抑制\",\"Antirrealimentación\":\"啸叫抑制\",\"Feedback Suppressor\":\"啸叫抑制\",\"Supresor de realimentación\":\"啸叫抑制\",\"Talkover Level\":\"Talkover 衰减量\",\"Talkover 衰减量\":\"Talkover 衰减量\",\"Talkover 衰減量\":\"Talkover 衰减量\",\"Nivel de Talkover\":\"Talkover 衰减量\",\"Talkover Resume\":\"Talkover 恢复速度\",\"Talkover 恢复速度\":\"Talkover 恢复速度\",\"Talkover 恢復速度\":\"Talkover 恢复速度\",\"Recuperación de Talkover\":\"Talkover 恢复速度\",\"Send to\":\"发送至\",\"发送至\":\"发送至\",\"傳送至\":\"发送至\",\"Enviar a\":\"发送至\",\"Send to Speakers\":\"发送至主音箱\",\"发送至主音箱\":\"发送至主音箱\",\"傳送至主喇叭\":\"发送至主音箱\",\"Enviar a altavoces\":\"发送至主音箱\",\"Send to Booth\":\"发送至监听音箱\",\"发送至监听音箱\":\"发送至监听音箱\",\"傳送至監聽喇叭\":\"发送至监听音箱\",\"Enviar a cabina\":\"发送至监听音箱\",\"Send to Booth & Speakers\":\"发送至监听与主音箱\",\"发送至监听与主音箱\":\"发送至监听与主音箱\",\"傳送至監聽與主喇叭\":\"发送至监听与主音箱\",\"Enviar a cabina y altavoces\":\"发送至监听与主音箱\",\"Send to Headphones\":\"发送至耳机\",\"发送至耳机\":\"发送至耳机\",\"傳送至耳機\":\"发送至耳机\",\"Enviar a auriculares\":\"发送至耳机\",\"Send to Zone\":\"发送至副区\",\"发送至副区\":\"发送至副区\",\"傳送至副區\":\"发送至副区\",\"Enviar a zona\":\"发送至副区\",\"View %1\":\"视图 %1\",\"视图 %1\":\"视图 %1\",\"視圖 %1\":\"视图 %1\",\"Vista %1\":\"视图 %1\",\"Dismiss\":\"关闭\",\"Descartar\":\"关闭\",\"Authorize\":\"授权\",\"授权\":\"授权\",\"授權\":\"授权\",\"Autorizar\":\"授权\",\"Start your journey\":\"开始使用\",\"开始使用\":\"开始使用\",\"開始使用\":\"开始使用\",\"Empezar\":\"开始使用\",\"Clear Stem Render Queue?\":\"清空 Stems 分轨队列？\",\"清空 Stems 分轨队列？\":\"清空 Stems 分轨队列？\",\"清空 Stems 分軌佇列？\":\"清空 Stems 分轨队列？\",\"¿Vaciar la cola de Stems?\":\"清空 Stems 分轨队列？\",\"Clearing the render will clear queued stem tracks and stop any rendering in progress.\":\"清空后将移除排队中的曲目并停止当前正在进行的 Stems 分轨。\",\"清空后将移除排队中的曲目并停止当前正在进行的 Stems 分轨。\":\"清空后将移除排队中的曲目并停止当前正在进行的 Stems 分轨。\",\"清空後將移除排隊中的曲目並停止目前進行中的 Stems 分軌。\":\"清空后将移除排队中的曲目并停止当前正在进行的 Stems 分轨。\",\"Vaciar la cola eliminará las pistas de Stems en espera y detendrá cualquier renderizado en curso.\":\"清空后将移除排队中的曲目并停止当前正在进行的 Stems 分轨。\",\"Please connect to the internet to sync the time.\":\"请连接网络以同步时间。\",\"请连接网络以同步时间。\":\"请连接网络以同步时间。\",\"請連線至網路以同步時間。\":\"请连接网络以同步时间。\",\"Conéctate a internet para sincronizar la hora.\":\"请连接网络以同步时间。\",\"Failed to set Time Zone.\":\"设置时区失败。\",\"设置时区失败。\":\"设置时区失败。\",\"設定時區失敗。\":\"设置时区失败。\",\"No se pudo ajustar la zona horaria.\":\"设置时区失败。\",\"Deck 1\":\"碟机 1\",\"碟机 1\":\"碟机 1\",\"碟機 1\":\"碟机 1\",\"Deck 2\":\"碟机 2\",\"碟机 2\":\"碟机 2\",\"碟機 2\":\"碟机 2\",\"Deck 3\":\"碟机 3\",\"碟机 3\":\"碟机 3\",\"碟機 3\":\"碟机 3\",\"Deck 4\":\"碟机 4\",\"碟机 4\":\"碟机 4\",\"碟機 4\":\"碟机 4\",\"Channel 1\":\"通道 1\",\"通道 1\":\"通道 1\",\"Canal 1\":\"通道 1\",\"Channel 2\":\"通道 2\",\"通道 2\":\"通道 2\",\"Canal 2\":\"通道 2\",\"Channel 3\":\"通道 3\",\"通道 3\":\"通道 3\",\"Canal 3\":\"通道 3\",\"Channel 4\":\"通道 4\",\"通道 4\":\"通道 4\",\"Canal 4\":\"通道 4\",\"Ch 1\":\"通道 1\",\"Can 1\":\"通道 1\",\"Ch 2\":\"通道 2\",\"Can 2\":\"通道 2\",\"Ch 3\":\"通道 3\",\"Can 3\":\"通道 3\",\"Ch 4\":\"通道 4\",\"Can 4\":\"通道 4\",\"Classic\":\"经典\",\"经典\":\"经典\",\"經典\":\"经典\",\"Clásico\":\"经典\",\"Wave\":\"波形模式\",\"波形模式\":\"波形模式\",\"Onda\":\"波形模式\",\"Art\":\"封面模式\",\"封面模式\":\"封面模式\",\"Carátula\":\"封面模式\",\"Single\":\"单层\",\"单层\":\"单层\",\"單層\":\"单层\",\"Simple\":\"单层\",\"Dual (Stacked)\":\"双层（上下）\",\"双层（上下）\":\"双层（上下）\",\"雙層（上下）\":\"双层（上下）\",\"Doble (apilado)\":\"双层（上下）\",\"Dual (Grouped)\":\"双层（并排）\",\"双层（并排）\":\"双层（并排）\",\"雙層（並排）\":\"双层（并排）\",\"Doble (agrupado)\":\"双层（并排）\",\"Dual\":\"双轨\",\"双轨\":\"双轨\",\"雙軌\":\"双轨\",\"Doble\":\"双轨\",\"Quad\":\"四轨\",\"四轨\":\"四轨\",\"四軌\":\"四轨\",\"Cuádruple\":\"四轨\",\"2 Decks\":\"2 轨\",\"2 轨\":\"2 轨\",\"2 軌\":\"2 轨\",\"2 decks\":\"2 轨\",\"4 Decks\":\"4 轨\",\"4 轨\":\"4 轨\",\"4 軌\":\"4 轨\",\"4 decks\":\"4 轨\",\"2 Waveforms\":\"2 条波形\",\"2 条波形\":\"2 条波形\",\"2 條波形\":\"2 条波形\",\"2 ondas\":\"2 条波形\",\"4 Waveforms\":\"4 条波形\",\"4 条波形\":\"4 条波形\",\"4 條波形\":\"4 条波形\",\"4 ondas\":\"4 条波形\",\"Horizontal\":\"横向\",\"横向\":\"横向\",\"橫向\":\"横向\",\"Vertical\":\"纵向\",\"纵向\":\"纵向\",\"縱向\":\"纵向\",\"Regular\":\"正常\",\"正常\":\"正常\",\"Sin cambiar\":\"正常\",\"Swapped\":\"互换\",\"互换\":\"互换\",\"互換\":\"互换\",\"Intercambiado\":\"互换\",\"Save to my drive\":\"保存到 U 盘\",\"保存到 U 盘\":\"保存到 U 盘\",\"儲存至隨身碟\":\"保存到 U 盘\",\"Guardar en mi unidad\":\"保存到 U 盘\",\"Saved\":\"已保存\",\"已保存\":\"已保存\",\"已儲存\":\"已保存\",\"Guardado\":\"已保存\",\"Load drive profile to device?\":\"将 U 盘中的配置加载到本机？\",\"将 U 盘中的配置加载到本机？\":\"将 U 盘中的配置加载到本机？\",\"將隨身碟中的設定檔載入至本機？\":\"将 U 盘中的配置加载到本机？\",\"¿Cargar en el dispositivo el perfil de la unidad?\":\"将 U 盘中的配置加载到本机？\",\"Normal\":\"标准\",\"Instant\":\"立即\",\"Instantáneo\":\"立即\",\"Motor Torque\":\"转盘扭矩\",\"转盘扭矩\":\"转盘扭矩\",\"轉盤扭力\":\"转盘扭矩\",\"Par del motor\":\"转盘扭矩\",\"Cue Position\":\"Cue 点\",\"Cue 点\":\"Cue 点\",\"Cue 點\":\"Cue 点\",\"Posición Cue\":\"Cue 点\",\"Track Start\":\"曲目开头\",\"曲目开头\":\"曲目开头\",\"曲目開頭\":\"曲目开头\",\"Inicio de pista\":\"曲目开头\",\"Censor\":\"消音倒放\",\"消音倒放\":\"消音倒放\",\"Acapella/Instrumental FX\":\"人声/伴奏分轨效果\",\"人声/伴奏分轨效果\":\"人声/伴奏分轨效果\",\"人聲/伴奏分軌效果\":\"人声/伴奏分轨效果\",\"FX Acapella/Instrumental\":\"人声/伴奏分轨效果\",\"Primary\":\"主按钮\",\"主按钮\":\"主按钮\",\"主按鈕\":\"主按钮\",\"Principal\":\"主按钮\",\"Min\":\"最低\",\"最低\":\"最低\",\"Mín.\":\"最低\",\"Bar\":\"小节\",\"小节\":\"小节\",\"小節\":\"小节\",\"Compás\":\"小节\",\"Beat\":\"节拍\",\"节拍\":\"节拍\",\"節拍\":\"节拍\",\"Tempo\":\"速度\",\"速度\":\"速度\",\"Toggle\":\"直接切换\",\"直接切换\":\"直接切换\",\"直接切換\":\"直接切换\",\"Alternar\":\"直接切换\",\"Shift Disable\":\"Shift 关闭\",\"Shift 关闭\":\"Shift 关闭\",\"Shift 關閉\":\"Shift 关闭\",\"Desactivar con Shift\":\"Shift 关闭\",\"Pitch Bend\":\"变速微调\",\"变速微调\":\"变速微调\",\"變速微調\":\"变速微调\",\"Range\":\"变速范围\",\"Rango\":\"变速范围\",\"Fixed\":\"固定\",\"固定\":\"固定\",\"Fijo\":\"固定\",\"Progressive\":\"渐进\",\"渐进\":\"渐进\",\"漸進\":\"渐进\",\"Progresivo\":\"渐进\",\"Strict\":\"严格\",\"严格\":\"严格\",\"嚴格\":\"严格\",\"Estricto\":\"严格\",\"Fuzzy\":\"宽松\",\"宽松\":\"宽松\",\"寬鬆\":\"宽松\",\"Aproximado\":\"宽松\",\"Momentary\":\"按住播放\",\"按住播放\":\"按住播放\",\"Momentáneo\":\"按住播放\",\"Trigger\":\"触发\",\"触发\":\"触发\",\"觸發\":\"触发\",\"Disparo\":\"触发\",\"Reloop\":\"重新循环\",\"重新循环\":\"重新循环\",\"重新循環\":\"重新循环\",\"Disable\":\"停用\",\"停用\":\"停用\",\"Desactivar\":\"停用\",\"Enable\":\"仅激活\",\"仅激活\":\"仅激活\",\"僅啟用\":\"仅激活\",\"Activar\":\"仅激活\",\"Filename\":\"文件名\",\"文件名\":\"文件名\",\"檔案名稱\":\"文件名\",\"Nombre de archivo\":\"文件名\",\"Metadata\":\"内嵌标签\",\"内嵌标签\":\"内嵌标签\",\"內嵌標籤\":\"内嵌标签\",\"Metadatos\":\"内嵌标签\",\"Static\":\"静态\",\"静态\":\"静态\",\"靜態\":\"静态\",\"Estático\":\"静态\",\"Dynamic\":\"动态\",\"动态\":\"动态\",\"動態\":\"动态\",\"Dinámico\":\"动态\",\"Beat Phase\":\"节拍相位\",\"节拍相位\":\"节拍相位\",\"節拍相位\":\"节拍相位\",\"Fase del beat\":\"节拍相位\",\"Beat Keeper\":\"四拍指示\",\"四拍指示\":\"四拍指示\",\"Half\":\"半幅\",\"半幅\":\"半幅\",\"Mitad\":\"半幅\",\"Full\":\"全幅\",\"全幅\":\"全幅\",\"Completo\":\"全幅\",\"Long Press\":\"长按\",\"长按\":\"长按\",\"長按\":\"长按\",\"Pulsación larga\":\"长按\",\"Sharps\":\"升号 (♯)\",\"升号 (♯)\":\"升号 (♯)\",\"升記號 (♯)\":\"升号 (♯)\",\"Sostenidos\":\"升号 (♯)\",\"Flats\":\"降号 (♭)\",\"降号 (♭)\":\"降号 (♭)\",\"降記號 (♭)\":\"降号 (♭)\",\"Bemoles\":\"降号 (♭)\",\"Match\":\"完全相同\",\"完全相同\":\"完全相同\",\"Compatible\":\"兼容调性\",\"兼容调性\":\"兼容调性\",\"相容調性\":\"兼容调性\",\"Smart\":\"智能\",\"智能\":\"智能\",\"智慧\":\"智能\",\"Inteligente\":\"智能\",\"15m\":\"15 分钟\",\"15 分钟\":\"15 分钟\",\"15 分鐘\":\"15 分钟\",\"15 min\":\"15 分钟\",\"30m\":\"30 分钟\",\"30 分钟\":\"30 分钟\",\"30 分鐘\":\"30 分钟\",\"30 min\":\"30 分钟\",\"60m\":\"60 分钟\",\"60 分钟\":\"60 分钟\",\"60 分鐘\":\"60 分钟\",\"60 min\":\"60 分钟\",\"MPCe LED Bloom\":\"MPCe 打击垫光晕\",\"MPCe 打击垫光晕\":\"MPCe 打击垫光晕\",\"MPCe 打擊墊光暈\":\"MPCe 打击垫光晕\",\"Remove Stems Support\":\"移除 Stems 分轨组件\",\"移除 Stems 分轨组件\":\"移除 Stems 分轨组件\",\"移除 Stems 分軌組件\":\"移除 Stems 分轨组件\",\"Quitar soporte de Stems\":\"移除 Stems 分轨组件\",\"Download Stems Support\":\"下载 Stems 分轨组件\",\"下载 Stems 分轨组件\":\"下载 Stems 分轨组件\",\"下載 Stems 分軌組件\":\"下载 Stems 分轨组件\",\"Descargar soporte de Stems\":\"下载 Stems 分轨组件\",\"Remove\":\"移除\",\"移除\":\"移除\",\"Quitar\":\"移除\",\"Download\":\"下载\",\"下载\":\"下载\",\"下載\":\"下载\",\"Descargar\":\"下载\",\"Main\":\"主输出\",\"主输出\":\"主输出\",\"主輸出\":\"主输出\",\"Master\":\"主输出\",\"Channel\":\"通道\",\"Canal\":\"通道\",\"Playlist Deck Crossfade Time\":\"歌单混音过渡时间\",\"歌单混音过渡时间\":\"歌单混音过渡时间\",\"歌單混音過渡時間\":\"歌单混音过渡时间\",\"Tiempo de crossfade del Playlist Deck\":\"歌单混音过渡时间\",\"Isolate\":\"隔离 (ISO)\",\"隔离 (ISO)\":\"隔离 (ISO)\",\"隔離 (ISO)\":\"隔离 (ISO)\",\"Aislar\":\"隔离 (ISO)\",\"Invert\":\"左右反转\",\"左右反转\":\"左右反转\",\"左右反轉\":\"左右反转\",\"Invertir\":\"左右反转\",\"Kill\":\"完全静音\",\"完全静音\":\"完全静音\",\"完全靜音\":\"完全静音\",\"Bleed\":\"保留直通\",\"保留直通\":\"保留直通\",\"Fader Echo Beats\":\"推子回音拍数\",\"推子回音拍数\":\"推子回音拍数\",\"推桿回音拍數\":\"推子回音拍数\",\"Beats de Fader Echo\":\"推子回音拍数\",\"Fader Echo Feedback\":\"推子回音反馈\",\"推子回音反馈\":\"推子回音反馈\",\"推桿回音回授\":\"推子回音反馈\",\"Realimentación de Fader Echo\":\"推子回音反馈\",\"Default\":\"恢复默认\",\"Predeterminado\":\"恢复默认\",\"Recall\":\"保持设置\",\"保持设置\":\"保持设置\",\"保留設定\":\"保持设置\",\"Recuperar\":\"保持设置\",\"Fast\":\"快\",\"Rápido\":\"快\",\"Mic Attenuation\":\"麦克风衰减\",\"麦克风衰减\":\"麦克风衰减\",\"麥克風衰減\":\"麦克风衰减\",\"Atenuación del mic\":\"麦克风衰减\",\"Mic 1 Attenuation\":\"麦克风 1 衰减\",\"麦克风 1 衰减\":\"麦克风 1 衰减\",\"麥克風 1 衰減\":\"麦克风 1 衰减\",\"Atenuación del mic 1\":\"麦克风 1 衰减\",\"Mic 2 Attenuation\":\"麦克风 2 衰减\",\"麦克风 2 衰减\":\"麦克风 2 衰减\",\"麥克風 2 衰減\":\"麦克风 2 衰减\",\"Atenuación del mic 2\":\"麦克风 2 衰减\",\"Gate Threshold\":\"噪声门阈值\",\"噪声门阈值\":\"噪声门阈值\",\"噪音門閾值\":\"噪声门阈值\",\"Umbral de puerta\":\"噪声门阈值\",\"Mic 1 Gate Threshold\":\"麦克风 1 噪声门阈值\",\"麦克风 1 噪声门阈值\":\"麦克风 1 噪声门阈值\",\"麥克風 1 噪音門閾值\":\"麦克风 1 噪声门阈值\",\"Umbral de puerta del mic 1\":\"麦克风 1 噪声门阈值\",\"Mic 2 Gate Threshold\":\"麦克风 2 噪声门阈值\",\"麦克风 2 噪声门阈值\":\"麦克风 2 噪声门阈值\",\"麥克風 2 噪音門閾值\":\"麦克风 2 噪声门阈值\",\"Umbral de puerta del mic 2\":\"麦克风 2 噪声门阈值\",\"Talkover Threshold\":\"Talkover 触发阈值\",\"Talkover 触发阈值\":\"Talkover 触发阈值\",\"Talkover 觸發閾值\":\"Talkover 触发阈值\",\"Umbral de Talkover\":\"Talkover 触发阈值\",\"Mic 1 Talkover Threshold\":\"麦克风 1 Talkover 阈值\",\"麦克风 1 Talkover 阈值\":\"麦克风 1 Talkover 阈值\",\"麥克風 1 Talkover 閾值\":\"麦克风 1 Talkover 阈值\",\"Umbral de Talkover del mic 1\":\"麦克风 1 Talkover 阈值\",\"Mic 2 Talkover Threshold\":\"麦克风 2 Talkover 阈值\",\"麦克风 2 Talkover 阈值\":\"麦克风 2 Talkover 阈值\",\"麥克風 2 Talkover 閾值\":\"麦克风 2 Talkover 阈值\",\"Umbral de Talkover del mic 2\":\"麦克风 2 Talkover 阈值\",\"Mic 1 EQ\":\"麦克风 1 均衡器\",\"麦克风 1 均衡器\":\"麦克风 1 均衡器\",\"麥克風 1 等化器\":\"麦克风 1 均衡器\",\"EQ del mic 1\":\"麦克风 1 均衡器\",\"Mic 2 EQ\":\"麦克风 2 均衡器\",\"麦克风 2 均衡器\":\"麦克风 2 均衡器\",\"麥克風 2 等化器\":\"麦克风 2 均衡器\",\"EQ del mic 2\":\"麦克风 2 均衡器\",\"EQ\":\"均衡器 (EQ)\",\"均衡器 (EQ)\":\"均衡器 (EQ)\",\"等化器 (EQ)\":\"均衡器 (EQ)\",\"Mic Effects\":\"麦克风效果组\",\"麦克风效果组\":\"麦克风效果组\",\"麥克風效果組\":\"麦克风效果组\",\"Efectos de micrófono\":\"麦克风效果组\",\"Mic FX\":\"麦克风效果\",\"麦克风效果\":\"麦克风效果\",\"麥克風效果\":\"麦克风效果\",\"FX de micrófono\":\"麦克风效果\",\"Mic FX Amount\":\"麦克风效果量\",\"麦克风效果量\":\"麦克风效果量\",\"麥克風效果量\":\"麦克风效果量\",\"Cantidad de FX de micrófono\":\"麦克风效果量\",\"Mic FX Select\":\"麦克风效果选择\",\"麦克风效果选择\":\"麦克风效果选择\",\"麥克風效果選擇\":\"麦克风效果选择\",\"Selección de FX de micrófono\":\"麦克风效果选择\",\"Echo Feedback\":\"Echo 反馈\",\"Echo 反馈\":\"Echo 反馈\",\"Echo 回授\":\"Echo 反馈\",\"Realimentación del eco\":\"Echo 反馈\",\"Echo Speed\":\"Echo 速度\",\"Echo 速度\":\"Echo 速度\",\"Velocidad del eco\":\"Echo 速度\",\"Speakers\":\"主音箱\",\"主音箱\":\"主音箱\",\"主喇叭\":\"主音箱\",\"Altavoces\":\"主音箱\",\"Booth\":\"监听音箱\",\"监听音箱\":\"监听音箱\",\"監聽喇叭\":\"监听音箱\",\"Cabina\":\"监听音箱\",\"Headphones\":\"耳机\",\"耳机\":\"耳机\",\"耳機\":\"耳机\",\"Auriculares\":\"耳机\",\"Zone\":\"副区\",\"副区\":\"副区\",\"副區\":\"副区\",\"Zona\":\"副区\",\"Thru\":\"直通\",\"直通\":\"直通\",\"Left\":\"左\",\"左\":\"左\",\"Izquierda\":\"左\",\"Right\":\"右\",\"右\":\"右\",\"Derecha\":\"右\",\"Pre-Fader\":\"推子前\",\"推子前\":\"推子前\",\"推桿前\":\"推子前\",\"Pre-fader\":\"推子前\",\"Post-Fader\":\"推子后\",\"推子后\":\"推子后\",\"推桿後\":\"推子后\",\"Post-fader\":\"推子后\",\"Ableton Link Offset\":\"Ableton Link 延迟补偿\",\"Ableton Link 延迟补偿\":\"Ableton Link 延迟补偿\",\"Ableton Link 延遲補償\":\"Ableton Link 延迟补偿\",\"Desfase de Ableton Link\":\"Ableton Link 延迟补偿\",\"Connected\":\"已连接\",\"已连接\":\"已连接\",\"已連線\":\"已连接\",\"Conectado\":\"已连接\",\"Not Connected\":\"未连接\",\"未连接\":\"未连接\",\"未連線\":\"未连接\",\"No conectado\":\"未连接\",\"No Internet Connection\":\"无互联网连接\",\"无互联网连接\":\"无互联网连接\",\"無網際網路連線\":\"无互联网连接\",\"Sin conexión a internet\":\"无互联网连接\",\"No internet connection\":\"无互联网连接\",\"Strength\":\"信号强度\",\"信号强度\":\"信号强度\",\"訊號強度\":\"信号强度\",\"Intensidad\":\"信号强度\",\"IP Version 4 Address\":\"IPv4 地址\",\"IPv4 地址\":\"IPv4 地址\",\"IPv4 位址\":\"IPv4 地址\",\"Dirección IPv4\":\"IPv4 地址\",\"Login Credentials\":\"登录凭据\",\"登录凭据\":\"登录凭据\",\"登入憑證\":\"登录凭据\",\"Credenciales de inicio de sesión\":\"登录凭据\",\"Forget\":\"忘记\",\"忘记\":\"忘记\",\"忘記\":\"忘记\",\"Olvidar\":\"忘记\",\"Preferred Networks\":\"首选网络\",\"首选网络\":\"首选网络\",\"慣用網路\":\"首选网络\",\"Redes preferidas\":\"首选网络\",\"Available Networks\":\"可用网络\",\"可用网络\":\"可用网络\",\"可用網路\":\"可用网络\",\"Redes disponibles\":\"可用网络\",\"Searching for wireless networks\":\"正在搜索无线网络\",\"正在搜索无线网络\":\"正在搜索无线网络\",\"正在搜尋無線網路\":\"正在搜索无线网络\",\"Buscando redes inalámbricas\":\"正在搜索无线网络\",\"Wi-Fi is currently disabled.<br />To see available networks, first enable Wi-Fi.\":\"Wi-Fi 当前已关闭。<br />请先开启 Wi-Fi 以查看可用网络。\",\"Wi-Fi 当前已关闭。<br />请先开启 Wi-Fi 以查看可用网络。\":\"Wi-Fi 当前已关闭。<br />请先开启 Wi-Fi 以查看可用网络。\",\"Wi-Fi 目前已關閉。<br />請先開啟 Wi-Fi 以查看可用網路。\":\"Wi-Fi 当前已关闭。<br />请先开启 Wi-Fi 以查看可用网络。\",\"El Wi-Fi está desactivado.<br />Para ver las redes disponibles, activa primero el Wi-Fi.\":\"Wi-Fi 当前已关闭。<br />请先开启 Wi-Fi 以查看可用网络。\",\"Ensure you are connected to Wi-Fi to receive the latest updates and features\":\"请连接 Wi-Fi 以获取最新更新与功能\",\"请连接 Wi-Fi 以获取最新更新与功能\":\"请连接 Wi-Fi 以获取最新更新与功能\",\"請連線至 Wi-Fi 以取得最新更新與功能\":\"请连接 Wi-Fi 以获取最新更新与功能\",\"Conéctate al Wi-Fi para recibir las últimas actualizaciones y funciones\":\"请连接 Wi-Fi 以获取最新更新与功能\",\"Failed to connect to Wi-Fi network.\":\"连接 Wi-Fi 网络失败。\",\"连接 Wi-Fi 网络失败。\":\"连接 Wi-Fi 网络失败。\",\"連線至 Wi-Fi 網路失敗。\":\"连接 Wi-Fi 网络失败。\",\"No se pudo conectar a la red Wi-Fi.\":\"连接 Wi-Fi 网络失败。\",\"Password was not accepted.\":\"密码不正确。\",\"密码不正确。\":\"密码不正确。\",\"密碼不正確。\":\"密码不正确。\",\"La contraseña no es correcta.\":\"密码不正确。\",\"Lost connection to Wi-Fi network.\":\"Wi-Fi 网络连接已断开。\",\"Wi-Fi 网络连接已断开。\":\"Wi-Fi 网络连接已断开。\",\"Wi-Fi 網路連線已中斷。\":\"Wi-Fi 网络连接已断开。\",\"Se ha perdido la conexión con la red Wi-Fi.\":\"Wi-Fi 网络连接已断开。\",\"Paired Player\":\"双碟机配对\",\"双碟机配对\":\"双碟机配对\",\"雙碟機配對\":\"双碟机配对\",\"Reproductor emparejado\":\"双碟机配对\",\"Paired Player: this player's active layer and the other player's active deck, one lane each\":\"双碟机配对：本机当前 Layer 与另一台碟机的当前轨各占一条波形\",\"双碟机配对：本机当前 Layer 与另一台碟机的当前轨各占一条波形\":\"双碟机配对：本机当前 Layer 与另一台碟机的当前轨各占一条波形\",\"雙碟機配對：本機目前 Layer 與另一台碟機的目前軌各佔一條波形\":\"双碟机配对：本机当前 Layer 与另一台碟机的当前轨各占一条波形\",\"Reproductor emparejado: la capa activa de este reproductor y el deck activo del otro, una franja cada uno\":\"双碟机配对：本机当前 Layer 与另一台碟机的当前轨各占一条波形\",\"Paired Player needs 4-Deck Role Auto, 1+3, 2+4, 1 or 2\":\"双碟机配对需要四轨角色为自动、1+3、2+4、1 或 2\",\"双碟机配对需要四轨角色为自动、1+3、2+4、1 或 2\":\"双碟机配对需要四轨角色为自动、1+3、2+4、1 或 2\",\"雙碟機配對需要四軌角色為自動、1+3、2+4、1 或 2\":\"双碟机配对需要四轨角色为自动、1+3、2+4、1 或 2\",\"Reproductor emparejado necesita Rol de 4 decks en Automático, 1+3, 2+4, 1 o 2\":\"双碟机配对需要四轨角色为自动、1+3、2+4、1 或 2\",\"No paired player\":\"未连接配对碟机\",\"未连接配对碟机\":\"未连接配对碟机\",\"未連接配對碟機\":\"未连接配对碟机\",\"Sin reproductor emparejado\":\"未连接配对碟机\",\"Linked View\":\"联机视图\",\"联机视图\":\"联机视图\",\"聯機視圖\":\"联机视图\",\"Vista vinculada\":\"联机视图\",\"Single / Dual layer: Shift + Layer, or Layout > PERFORMANCE LAYOUT > Deck Layout\":\"单层 / 双层：Shift + Layer，或 布局 > 演出布局 > 碟机排列\",\"单层 / 双层：Shift + Layer，或 布局 > 演出布局 > 碟机排列\":\"单层 / 双层：Shift + Layer，或 布局 > 演出布局 > 碟机排列\",\"單層 / 雙層：Shift + Layer，或 版面 > 演出配置 > 碟機排列\":\"单层 / 双层：Shift + Layer，或 布局 > 演出布局 > 碟机排列\",\"Simple / Doble: Shift + Layer, o Disposición > DISPOSICIÓN DE ACTUACIÓN > Disposición de decks\":\"单层 / 双层：Shift + Layer，或 布局 > 演出布局 > 碟机排列\",\"Stock\":\"原厂\",\"原厂\":\"原厂\",\"原廠\":\"原厂\",\"Original\":\"原厂\",\"Preparing USB…\":\"正在准备 USB…\",\"正在准备 USB…\":\"正在准备 USB…\",\"正在準備 USB…\":\"正在准备 USB…\",\"Preparando el USB…\":\"正在准备 USB…\",\"Loading USB…\":\"U盘载入中…\",\"U盘载入中…\":\"U盘载入中…\",\"隨身碟載入中…\":\"U盘载入中…\",\"Cargando USB…\":\"U盘载入中…\",\"Loading SD card…\":\"SD 卡载入中…\",\"SD 卡载入中…\":\"SD 卡载入中…\",\"SD 卡載入中…\":\"SD 卡载入中…\",\"Cargando tarjeta SD…\":\"SD 卡载入中…\",\"Importing rekordbox library…\":\"正在导入 rekordbox 曲库…\",\"正在导入 rekordbox 曲库…\":\"正在导入 rekordbox 曲库…\",\"正在匯入 rekordbox 曲庫…\":\"正在导入 rekordbox 曲库…\",\"Importando la biblioteca de rekordbox…\":\"正在导入 rekordbox 曲库…\",\"Opening rekordbox library…\":\"正在打开 rekordbox 曲库…\",\"正在打开 rekordbox 曲库…\":\"正在打开 rekordbox 曲库…\",\"正在開啟 rekordbox 曲庫…\":\"正在打开 rekordbox 曲库…\",\"Abriendo la biblioteca de rekordbox…\":\"正在打开 rekordbox 曲库…\",\"Waiting for other decks to finish…\":\"正在等待其他碟机完成…\",\"正在等待其他碟机完成…\":\"正在等待其他碟机完成…\",\"正在等待其他播放機完成…\":\"正在等待其他碟机完成…\",\"Esperando a que terminen los otros decks…\":\"正在等待其他碟机完成…\",\"USB conversion timed out\":\"U盘载入超时\",\"U盘载入超时\":\"U盘载入超时\",\"隨身碟載入逾時\":\"U盘载入超时\",\"Tiempo de espera de carga USB agotado\":\"U盘载入超时\",\"USB conversion failed\":\"U盘载入失败\",\"U盘载入失败\":\"U盘载入失败\",\"隨身碟載入失敗\":\"U盘载入失败\",\"Error al cargar el USB\":\"U盘载入失败\",\"SD card conversion timed out\":\"SD 卡载入超时\",\"SD 卡载入超时\":\"SD 卡载入超时\",\"SD 卡載入逾時\":\"SD 卡载入超时\",\"Tiempo de espera de carga de tarjeta SD agotado\":\"SD 卡载入超时\",\"SD card conversion failed\":\"SD 卡载入失败\",\"SD 卡载入失败\":\"SD 卡载入失败\",\"SD 卡載入失敗\":\"SD 卡载入失败\",\"Error al cargar la tarjeta SD\":\"SD 卡载入失败\",\"Output Source\":\"输出来源\",\"输出来源\":\"输出来源\",\"輸出來源\":\"输出来源\",\"Fuente de salida\":\"输出来源\",\"Settings copy\":\"复制设置\",\"复制设置\":\"复制设置\",\"複製設定\":\"复制设置\",\"Copia de ajustes\":\"复制设置\",\"Copy settings from another deck\":\"从另一台设备复制设置\",\"从另一台设备复制设置\":\"从另一台设备复制设置\",\"從另一台裝置複製設定\":\"从另一台设备复制设置\",\"Copiar ajustes de otro deck\":\"从另一台设备复制设置\",\"Select a deck\":\"选择设备\",\"选择设备\":\"选择设备\",\"選擇裝置\":\"选择设备\",\"Selecciona un deck\":\"选择设备\",\"Copy settings\":\"复制设置\",\"Copiar ajustes\":\"复制设置\",\"Undo last copy\":\"撤销上次复制\",\"撤销上次复制\":\"撤销上次复制\",\"復原上次複製\":\"撤销上次复制\",\"Deshacer última copia\":\"撤销上次复制\",\"Stock preferences\":\"原厂偏好设置\",\"原厂偏好设置\":\"原厂偏好设置\",\"原廠偏好設定\":\"原厂偏好设置\",\"Preferencias de fábrica\":\"原厂偏好设置\",\"EngineX settings\":\"EngineX 设置\",\"EngineX 设置\":\"EngineX 设置\",\"EngineX 設定\":\"EngineX 设置\",\"Ajustes de EngineX\":\"EngineX 设置\",\"Skipped settings\":\"已跳过的设置\",\"已跳过的设置\":\"已跳过的设置\",\"已略過的設定\":\"已跳过的设置\",\"Ajustes omitidos\":\"已跳过的设置\",\"Engine will restart and playback will stop.\":\"Engine 将重启，播放会停止。\",\"Engine 将重启，播放会停止。\":\"Engine 将重启，播放会停止。\",\"Engine 將重新啟動，播放會停止。\":\"Engine 将重启，播放会停止。\",\"Engine se reiniciará y la reproducción se detendrá.\":\"Engine 将重启，播放会停止。\",\"Player number, role, colours and identity stay on this deck.\":\"保留本机的碟机编号、角色、颜色和身份信息。\",\"保留本机的碟机编号、角色、颜色和身份信息。\":\"保留本机的碟机编号、角色、颜色和身份信息。\",\"保留本機的碟機編號、角色、顏色與身分資訊。\":\"保留本机的碟机编号、角色、颜色和身份信息。\",\"El número de reproductor, rol, colores e identidad se mantienen en este deck.\":\"保留本机的碟机编号、角色、颜色和身份信息。\",\"Allow settings copy?\":\"允许复制设置？\",\"允许复制设置？\":\"允许复制设置？\",\"允許複製設定？\":\"允许复制设置？\",\"¿Permitir copia de ajustes?\":\"允许复制设置？\",\"Allow this deck to read your preferences once?\":\"允许这台设备读取一次偏好设置？\",\"允许这台设备读取一次偏好设置？\":\"允许这台设备读取一次偏好设置？\",\"允許這台裝置讀取一次偏好設定？\":\"允许这台设备读取一次偏好设置？\",\"¿Permitir que este deck lea tus preferencias una vez?\":\"允许这台设备读取一次偏好设置？\",\"Approve the request on the source deck\":\"请在来源设备上允许此次请求\",\"请在来源设备上允许此次请求\":\"请在来源设备上允许此次请求\",\"請在來源裝置上允許此次要求\":\"请在来源设备上允许此次请求\",\"Aprueba la solicitud en el deck de origen\":\"请在来源设备上允许此次请求\",\"Pause playback before copying or undoing settings\":\"请先暂停播放，再复制或撤销设置\",\"请先暂停播放，再复制或撤销设置\":\"请先暂停播放，再复制或撤销设置\",\"請先暫停播放，再複製或復原設定\":\"请先暂停播放，再复制或撤销设置\",\"Pausa la reproducción antes de copiar o deshacer ajustes\":\"请先暂停播放，再复制或撤销设置\",\"Include EngineX settings\":\"包含 EngineX 设置\",\"包含 EngineX 设置\":\"包含 EngineX 设置\",\"包含 EngineX 設定\":\"包含 EngineX 设置\",\"Incluir ajustes de EngineX\":\"包含 EngineX 设置\",\"Previous settings restored\":\"已恢复之前的设置\",\"已恢复之前的设置\":\"已恢复之前的设置\",\"已還原先前的設定\":\"已恢复之前的设置\",\"Ajustes anteriores restaurados\":\"已恢复之前的设置\",\"Settings copied\":\"设置已复制\",\"设置已复制\":\"设置已复制\",\"設定已複製\":\"设置已复制\",\"Ajustes copiados\":\"设置已复制\",\"Settings request failed\":\"设置请求失败\",\"设置请求失败\":\"设置请求失败\",\"設定要求失敗\":\"设置请求失败\",\"Error en la solicitud de ajustes\":\"设置请求失败\",\"Settings request timed out\":\"设置请求超时\",\"设置请求超时\":\"设置请求超时\",\"設定要求逾時\":\"设置请求超时\",\"Tiempo de espera agotado para la solicitud de ajustes\":\"设置请求超时\",\"Engine did not finish loading the profile\":\"Engine 未能完成加载设置\",\"Engine 未能完成加载设置\":\"Engine 未能完成加载设置\",\"Engine 未能完成載入設定\":\"Engine 未能完成加载设置\",\"Engine no terminó de cargar el perfil\":\"Engine 未能完成加载设置\",\"native preferences are not ready\":\"原厂偏好设置尚未就绪\",\"原厂偏好设置尚未就绪\":\"原厂偏好设置尚未就绪\",\"原廠偏好設定尚未就緒\":\"原厂偏好设置尚未就绪\",\"las preferencias de fábrica no están listas\":\"原厂偏好设置尚未就绪\",\"source is not a discovered EngineX peer\":\"来源设备已离线，请重新选择\",\"来源设备已离线，请重新选择\":\"来源设备已离线，请重新选择\",\"來源裝置已離線，請重新選擇\":\"来源设备已离线，请重新选择\",\"el origen no es un par EngineX detectado\":\"来源设备已离线，请重新选择\",\"could not reach source deck\":\"无法连接来源设备\",\"无法连接来源设备\":\"无法连接来源设备\",\"無法連線至來源裝置\":\"无法连接来源设备\",\"no se pudo conectar con el deck de origen\":\"无法连接来源设备\",\"source deck cannot accept this request\":\"来源设备暂时无法接受请求\",\"来源设备暂时无法接受请求\":\"来源设备暂时无法接受请求\",\"來源裝置暫時無法接受要求\":\"来源设备暂时无法接受请求\",\"el deck de origen no puede aceptar esta solicitud\":\"来源设备暂时无法接受请求\",\"settings request expired\":\"复制设置请求已过期\",\"复制设置请求已过期\":\"复制设置请求已过期\",\"複製設定要求已過期\":\"复制设置请求已过期\",\"la solicitud de ajustes ha caducado\":\"复制设置请求已过期\",\"source screen authentication required\":\"来源设备验证未完成，请重试\",\"来源设备验证未完成，请重试\":\"来源设备验证未完成，请重试\",\"來源裝置驗證未完成，請重試\":\"来源设备验证未完成，请重试\",\"se requiere autenticación en la pantalla de origen\":\"来源设备验证未完成，请重试\",\"no settings copy to undo\":\"没有可撤销的设置复制\",\"没有可撤销的设置复制\":\"没有可撤销的设置复制\",\"沒有可復原的設定複製\":\"没有可撤销的设置复制\",\"no hay copia de ajustes para deshacer\":\"没有可撤销的设置复制\",\"pause playback before copying or undoing settings\":\"请先暂停播放，再复制或撤销设置\",\"pausa la reproducción antes de copiar o deshacer ajustes\":\"请先暂停播放，再复制或撤销设置\",\"Engine did not accept every preference; restore the previous settings\":\"Engine 未接受全部设置，请恢复之前的设置\",\"Engine 未接受全部设置，请恢复之前的设置\":\"Engine 未接受全部设置，请恢复之前的设置\",\"Engine 未接受全部設定，請還原先前的設定\":\"Engine 未接受全部设置，请恢复之前的设置\",\"Engine no aceptó todas las preferencias; restaura los ajustes anteriores\":\"Engine 未接受全部设置，请恢复之前的设置\",\"settings import failed; undo restores the previous settings\":\"设置导入失败，可撤销以恢复之前的设置\",\"设置导入失败，可撤销以恢复之前的设置\":\"设置导入失败，可撤销以恢复之前的设置\",\"設定匯入失敗，可復原以還原先前的設定\":\"设置导入失败，可撤销以恢复之前的设置\",\"error al importar ajustes; deshacer restaura los ajustes anteriores\":\"设置导入失败，可撤销以恢复之前的设置\",\"select a local USB or SD drive\":\"请选择本机 USB 或 SD 存储设备\",\"请选择本机 USB 或 SD 存储设备\":\"请选择本机 USB 或 SD 存储设备\",\"請選擇本機 USB 或 SD 儲存裝置\":\"请选择本机 USB 或 SD 存储设备\",\"selecciona una unidad local USB o SD\":\"请选择本机 USB 或 SD 存储设备\",\"could not read the native drive profile\":\"无法读取存储设备上的原厂设置\",\"无法读取存储设备上的原厂设置\":\"无法读取存储设备上的原厂设置\",\"無法讀取儲存裝置上的原廠設定\":\"无法读取存储设备上的原厂设置\",\"no se pudo leer el perfil de la unidad nativa\":\"无法读取存储设备上的原厂设置\",\"EngineX profile is missing, invalid or belongs to a different native profile\":\"EngineX 设置文件缺失、无效或与原厂设置不匹配\",\"EngineX 设置文件缺失、无效或与原厂设置不匹配\":\"EngineX 设置文件缺失、无效或与原厂设置不匹配\",\"EngineX 設定檔遺失、無效或與原廠設定不符\":\"EngineX 设置文件缺失、无效或与原厂设置不匹配\",\"el perfil de EngineX falta, no es válido o pertenece a otro perfil nativo\":\"EngineX 设置文件缺失、无效或与原厂设置不匹配\",\"drive profile changed; review and confirm it again\":\"存储设备上的设置已更改，请重新确认\",\"存储设备上的设置已更改，请重新确认\":\"存储设备上的设置已更改，请重新确认\",\"儲存裝置上的設定已變更，請重新確認\":\"存储设备上的设置已更改，请重新确认\",\"el perfil de la unidad ha cambiado; revísalo y confírmalo de nuevo\":\"存储设备上的设置已更改，请重新确认\",\"No Track Loaded\":\"未加载曲目\",\"未加载曲目\":\"未加载曲目\",\"未載入曲目\":\"未加载曲目\",\"No hay pista cargada\":\"未加载曲目\",\"Crossfader Calibration\":\"交叉推子校准\",\"交叉推子校准\":\"交叉推子校准\",\"交叉推桿校準\":\"交叉推子校准\",\"Calibración del crossfader\":\"交叉推子校准\",\"Slowly and smoothly move the fader from right to left twice. Avoid applying excessive force at either endpoint.\":\"将推子从右向左缓慢平稳地推动两次，两端不要过度用力。\",\"将推子从右向左缓慢平稳地推动两次，两端不要过度用力。\":\"将推子从右向左缓慢平稳地推动两次，两端不要过度用力。\",\"將推桿從右向左緩慢平穩地推動兩次，兩端不要過度用力。\":\"将推子从右向左缓慢平稳地推动两次，两端不要过度用力。\",\"Mueve el fader despacio y con suavidad de derecha a izquierda dos veces. No hagas demasiada fuerza en los extremos.\":\"将推子从右向左缓慢平稳地推动两次，两端不要过度用力。\",\"Log Out\":\"退出登录\",\"Cerrar sesión\":\"退出登录\",\"Account in use\":\"账号正在使用中\",\"账号正在使用中\":\"账号正在使用中\",\"帳號使用中\":\"账号正在使用中\",\"Cuenta en uso\":\"账号正在使用中\",\"Are you sure you want to discard the recording?\":\"确定要丢弃这段录音吗？\",\"确定要丢弃这段录音吗？\":\"确定要丢弃这段录音吗？\",\"確定要捨棄這段錄音嗎？\":\"确定要丢弃这段录音吗？\",\"¿Seguro que quieres descartar la grabación?\":\"确定要丢弃这段录音吗？\",\"Artist\":\"艺人\",\"艺人\":\"艺人\",\"藝人\":\"艺人\",\"Artista\":\"艺人\",\"Authorized\":\"已授权\",\"已授权\":\"已授权\",\"已授權\":\"已授权\",\"Autorizado\":\"已授权\",\"Authorized For Offline Streaming\":\"已授权离线流媒体\",\"已授权离线流媒体\":\"已授权离线流媒体\",\"已授權離線串流\":\"已授权离线流媒体\",\"Autorizado para streaming sin conexión\":\"已授权离线流媒体\",\"CONNECTION LOST. Reconnect to continue playing playlist.\":\"连接已断开。重新连接后可继续播放歌单。\",\"连接已断开。重新连接后可继续播放歌单。\":\"连接已断开。重新连接后可继续播放歌单。\",\"連線已中斷。重新連線後可繼續播放歌單。\":\"连接已断开。重新连接后可继续播放歌单。\",\"CONEXIÓN PERDIDA. Vuelve a conectar para seguir reproduciendo la lista.\":\"连接已断开。重新连接后可继续播放歌单。\",\"CONT.\":\"续播\",\"续播\":\"续播\",\"續播\":\"续播\",\"Checking for update\":\"正在检查更新\",\"正在检查更新\":\"正在检查更新\",\"正在檢查更新\":\"正在检查更新\",\"Buscando actualizaciones\":\"正在检查更新\",\"Choose your Database\":\"选择数据库\",\"选择数据库\":\"选择数据库\",\"選擇資料庫\":\"选择数据库\",\"Elige tu base de datos\":\"选择数据库\",\"Connect your Engine profile to your hardware.\":\"将你的 Engine 账号与设备绑定。\",\"将你的 Engine 账号与设备绑定。\":\"将你的 Engine 账号与设备绑定。\",\"將你的 Engine 帳號與裝置綁定。\":\"将你的 Engine 账号与设备绑定。\",\"Conecta tu perfil de Engine a tu equipo.\":\"将你的 Engine 账号与设备绑定。\",\"Current Dropbox database will not be available during the download process.\":\"下载期间当前的 Dropbox 数据库将不可用。\",\"下载期间当前的 Dropbox 数据库将不可用。\":\"下载期间当前的 Dropbox 数据库将不可用。\",\"下載期間目前的 Dropbox 資料庫將無法使用。\":\"下载期间当前的 Dropbox 数据库将不可用。\",\"La base de datos actual de Dropbox no estará disponible durante la descarga.\":\"下载期间当前的 Dropbox 数据库将不可用。\",\"Delete Anchor\":\"删除锚点\",\"删除锚点\":\"删除锚点\",\"刪除錨點\":\"删除锚点\",\"Borrar ancla\":\"删除锚点\",\"Delete local content\":\"删除本地内容\",\"删除本地内容\":\"删除本地内容\",\"刪除本機內容\":\"删除本地内容\",\"Borrar contenido local\":\"删除本地内容\",\"Destination\":\"目标位置\",\"目标位置\":\"目标位置\",\"目標位置\":\"目标位置\",\"Destino\":\"目标位置\",\"Device Became Inactive\":\"设备已变为非活动状态\",\"设备已变为非活动状态\":\"设备已变为非活动状态\",\"裝置已變為非使用中\":\"设备已变为非活动状态\",\"Dispositivo inactivo\":\"设备已变为非活动状态\",\"Device Type\":\"设备类型\",\"设备类型\":\"设备类型\",\"裝置類型\":\"设备类型\",\"Tipo de dispositivo\":\"设备类型\",\"Downbeat Left\":\"强拍左移\",\"强拍左移\":\"强拍左移\",\"強拍左移\":\"强拍左移\",\"Downbeat a la izquierda\":\"强拍左移\",\"Downbeat Right\":\"强拍右移\",\"强拍右移\":\"强拍右移\",\"強拍右移\":\"强拍右移\",\"Downbeat a la derecha\":\"强拍右移\",\"Download completed\":\"下载完成\",\"下载完成\":\"下载完成\",\"下載完成\":\"下载完成\",\"Descarga completada\":\"下载完成\",\"Engine DJ Profiles\":\"Engine DJ 账号\",\"Engine DJ 账号\":\"Engine DJ 账号\",\"Engine DJ 帳號\":\"Engine DJ 账号\",\"Perfiles de Engine DJ\":\"Engine DJ 账号\",\"Engine Library unsupported\":\"不支持此 Engine 曲库\",\"不支持此 Engine 曲库\":\"不支持此 Engine 曲库\",\"不支援此 Engine 曲庫\":\"不支持此 Engine 曲库\",\"Biblioteca no compatible\":\"不支持此 Engine 曲库\",\"Enter the password for '\":\"输入密码：'\",\"输入密码：'\":\"输入密码：'\",\"輸入密碼：'\":\"输入密码：'\",\"Introduce la contraseña de '\":\"输入密码：'\",\"Fader FX\":\"推子效果\",\"推子效果\":\"推子效果\",\"推桿效果\":\"推子效果\",\"FX de fader\":\"推子效果\",\"Firmware version mismatch\":\"固件版本不一致\",\"固件版本不一致\":\"固件版本不一致\",\"韌體版本不一致\":\"固件版本不一致\",\"Versiones de firmware distintas\":\"固件版本不一致\",\"Follow Lead Deck\":\"跟随主导碟机\",\"跟随主导碟机\":\"跟随主导碟机\",\"跟隨主導碟機\":\"跟随主导碟机\",\"Seguir al deck líder\":\"跟随主导碟机\",\"Incompatible Format\":\"格式不兼容\",\"格式不兼容\":\"格式不兼容\",\"格式不相容\":\"格式不兼容\",\"Formato incompatible\":\"格式不兼容\",\"Insert Anchor\":\"插入锚点\",\"插入锚点\":\"插入锚点\",\"插入錨點\":\"插入锚点\",\"Insertar ancla\":\"插入锚点\",\"LIBRARY\":\"曲库\",\"BIBLIOTECA\":\"曲库\",\"Loading to Sampler\":\"正在加载到采样器\",\"正在加载到采样器\":\"正在加载到采样器\",\"正在載入取樣器\":\"正在加载到采样器\",\"Cargando en el sampler\":\"正在加载到采样器\",\"Loading..\":\"加载中…\",\"加载中…\":\"加载中…\",\"載入中…\":\"加载中…\",\"Local Drive\":\"本地磁盘\",\"本地磁盘\":\"本地磁盘\",\"本機磁碟\":\"本地磁盘\",\"Unidad local\":\"本地磁盘\",\"Lock\":\"锁定\",\"Bloquear\":\"锁定\",\"Locked\":\"已锁定\",\"已锁定\":\"已锁定\",\"已鎖定\":\"已锁定\",\"Bloqueado\":\"已锁定\",\"Login & Device Registration Successful\":\"登录并注册设备成功\",\"登录并注册设备成功\":\"登录并注册设备成功\",\"登入並註冊裝置成功\":\"登录并注册设备成功\",\"Inicio de sesión y registro del dispositivo correctos\":\"登录并注册设备成功\",\"Login Successful\":\"登录成功\",\"登录成功\":\"登录成功\",\"登入成功\":\"登录成功\",\"Inicio de sesión correcto\":\"登录成功\",\"Match Rules\":\"Match 规则\",\"Match 规则\":\"Match 规则\",\"Match 規則\":\"Match 规则\",\"Reglas de Match\":\"Match 规则\",\"Maximizing Recording Volume\":\"正在优化录音音量\",\"正在优化录音音量\":\"正在优化录音音量\",\"正在最佳化錄音音量\":\"正在优化录音音量\",\"Maximizando el volumen de grabación\":\"正在优化录音音量\",\"Media not ejected properly. This can corrupt the database. Eject before removing.\":\"存储设备未正确弹出，可能损坏数据库。请先弹出再拔出。\",\"存储设备未正确弹出，可能损坏数据库。请先弹出再拔出。\":\"存储设备未正确弹出，可能损坏数据库。请先弹出再拔出。\",\"儲存裝置未正確退出，可能損壞資料庫。請先退出再拔除。\":\"存储设备未正确弹出，可能损坏数据库。请先弹出再拔出。\",\"El soporte no se expulsó correctamente. Esto puede dañar la base de datos. Expúlsalo antes de retirarlo.\":\"存储设备未正确弹出，可能损坏数据库。请先弹出再拔出。\",\"New UI\":\"新界面\",\"新界面\":\"新界面\",\"新介面\":\"新界面\",\"Nueva interfaz\":\"新界面\",\"No Accounts Found\":\"未找到账号\",\"未找到账号\":\"未找到账号\",\"找不到帳號\":\"未找到账号\",\"No se encontraron cuentas\":\"未找到账号\",\"No Update Available\":\"没有可用更新\",\"No hay actualizaciones\":\"没有可用更新\",\"No source drive available\":\"没有可用的来源盘\",\"没有可用的来源盘\":\"没有可用的来源盘\",\"沒有可用的來源磁碟\":\"没有可用的来源盘\",\"No hay unidad de origen\":\"没有可用的来源盘\",\"Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.\":\"节拍网格、Cue、Loop 和波形数据不会被保存，也不会显示已播放状态。要启用这些功能，请连接兼容的存储设备。\",\"节拍网格、Cue、Loop 和波形数据不会被保存，也不会显示已播放状态。要启用这些功能，请连接兼容的存储设备。\":\"节拍网格、Cue、Loop 和波形数据不会被保存，也不会显示已播放状态。要启用这些功能，请连接兼容的存储设备。\",\"節拍網格、Cue、Loop 和波形資料不會被儲存，也不會顯示已播放狀態。要啟用這些功能，請連接相容的儲存裝置。\":\"节拍网格、Cue、Loop 和波形数据不会被保存，也不会显示已播放状态。要启用这些功能，请连接兼容的存储设备。\",\"Los datos de beatgrid, cue, loop y forma de onda no se guardarán y no se mostrará el estado de reproducido. Para activar estas funciones, conecta una unidad compatible.\":\"节拍网格、Cue、Loop 和波形数据不会被保存，也不会显示已播放状态。要启用这些功能，请连接兼容的存储设备。\",\"Note: Existing streaming/cloud logins will be removed and tracks loaded to deck will be ejected.\":\"注意：现有的流媒体/云端登录将被移除，已加载到碟机的曲目将被退出。\",\"注意：现有的流媒体/云端登录将被移除，已加载到碟机的曲目将被退出。\":\"注意：现有的流媒体/云端登录将被移除，已加载到碟机的曲目将被退出。\",\"注意：現有的串流/雲端登入將被移除，已載入碟機的曲目將被退出。\":\"注意：现有的流媒体/云端登录将被移除，已加载到碟机的曲目将被退出。\",\"Nota: se eliminarán los inicios de sesión de streaming/nube y se expulsarán las pistas cargadas en los decks.\":\"注意：现有的流媒体/云端登录将被移除，已加载到碟机的曲目将被退出。\",\"OK\":\"确定\",\"Offline Device Limit Reached\":\"已达到离线设备上限\",\"已达到离线设备上限\":\"已达到离线设备上限\",\"已達離線裝置上限\":\"已达到离线设备上限\",\"Límite offline alcanzado\":\"已达到离线设备上限\",\"Offline Library Management\":\"离线曲库管理\",\"离线曲库管理\":\"离线曲库管理\",\"離線曲庫管理\":\"离线曲库管理\",\"Gestión de la biblioteca sin conexión\":\"离线曲库管理\",\"Offline Track Total\":\"离线曲目总数\",\"离线曲目总数\":\"离线曲目总数\",\"離線曲目總數\":\"离线曲目总数\",\"Total de pistas sin conexión\":\"离线曲目总数\",\"Or visit\":\"或访问\",\"或访问\":\"或访问\",\"或造訪\":\"或访问\",\"O visita\":\"或访问\",\"Or visit \":\"或访问 \",\"或访问 \":\"或访问 \",\"或造訪 \":\"或访问 \",\"O visita \":\"或访问 \",\"PLAYER\":\"碟机\",\"REPRODUCTOR\":\"碟机\",\"PLAYER %1\":\"碟机 %1\",\"碟机 %1\":\"碟机 %1\",\"碟機 %1\":\"碟机 %1\",\"REPRODUCTOR %1\":\"碟机 %1\",\"POWER LOSS\":\"断电\",\"断电\":\"断电\",\"斷電\":\"断电\",\"CORTE DE CORRIENTE\":\"断电\",\"Pause playback to enable\":\"暂停播放后可用\",\"暂停播放后可用\":\"暂停播放后可用\",\"暫停播放後可用\":\"暂停播放后可用\",\"Pausa la reproducción para activarlo\":\"暂停播放后可用\",\"Playback was stopped due to 5 consecutive errors. Please check your connection.\":\"连续 5 次出错，播放已停止。请检查网络连接。\",\"连续 5 次出错，播放已停止。请检查网络连接。\":\"连续 5 次出错，播放已停止。请检查网络连接。\",\"連續 5 次出錯，播放已停止。請檢查網路連線。\":\"连续 5 次出错，播放已停止。请检查网络连接。\",\"La reproducción se detuvo tras 5 errores seguidos. Comprueba tu conexión.\":\"连续 5 次出错，播放已停止。请检查网络连接。\",\"Players must be set to the same streaming quality to instant double.\":\"碟机需设为相同的流媒体音质才能 Instant Double。\",\"碟机需设为相同的流媒体音质才能 Instant Double。\":\"碟机需设为相同的流媒体音质才能 Instant Double。\",\"碟機需設為相同的串流音質才能 Instant Double。\":\"碟机需设为相同的流媒体音质才能 Instant Double。\",\"Los reproductores deben tener la misma calidad de streaming para usar Instant Double.\":\"碟机需设为相同的流媒体音质才能 Instant Double。\",\"Playlist Bank could not be assigned.\":\"无法分配 Playlist Bank。\",\"无法分配 Playlist Bank。\":\"无法分配 Playlist Bank。\",\"無法指派 Playlist Bank。\":\"无法分配 Playlist Bank。\",\"No se pudo asignar el Playlist Bank.\":\"无法分配 Playlist Bank。\",\"Playlist deck cannot be enabled as recording is in process.\":\"正在录音，无法启用歌单碟机。\",\"正在录音，无法启用歌单碟机。\":\"正在录音，无法启用歌单碟机。\",\"正在錄音，無法啟用歌單碟機。\":\"正在录音，无法启用歌单碟机。\",\"El Playlist Deck no se puede activar mientras se está grabando.\":\"正在录音，无法启用歌单碟机。\",\"Please ensure your internal drive has been formatted to exFAT\":\"请确认内置硬盘已格式化为 exFAT\",\"请确认内置硬盘已格式化为 exFAT\":\"请确认内置硬盘已格式化为 exFAT\",\"請確認內建硬碟已格式化為 exFAT\":\"请确认内置硬盘已格式化为 exFAT\",\"Asegúrate de que la unidad interna esté formateada en exFAT\":\"请确认内置硬盘已格式化为 exFAT\",\"Please reboot to activate.\":\"请重启以启用。\",\"请重启以启用。\":\"请重启以启用。\",\"請重新啟動以啟用。\":\"请重启以启用。\",\"Reinicia para activarlo.\":\"请重启以启用。\",\"Please shutdown device\":\"请关闭设备\",\"请关闭设备\":\"请关闭设备\",\"請關閉裝置\":\"请关闭设备\",\"Apaga el dispositivo\":\"请关闭设备\",\"Recording error\":\"录音出错\",\"录音出错\":\"录音出错\",\"錄音錯誤\":\"录音出错\",\"Error de grabación\":\"录音出错\",\"Release\":\"发行\",\"发行\":\"发行\",\"發行\":\"发行\",\"Lanzamiento\":\"发行\",\"Remove All Tracks\":\"移除全部曲目\",\"移除全部曲目\":\"移除全部曲目\",\"Quitar todas las pistas\":\"移除全部曲目\",\"Remove Offline Tracks\":\"移除离线曲目\",\"移除离线曲目\":\"移除离线曲目\",\"移除離線曲目\":\"移除离线曲目\",\"Quitar pistas sin conexión\":\"移除离线曲目\",\"Retry\":\"重试\",\"重试\":\"重试\",\"重試\":\"重试\",\"Reintentar\":\"重试\",\"SAVE TO MY DRIVE\":\"保存到我的盘\",\"保存到我的盘\":\"保存到我的盘\",\"儲存到我的磁碟\":\"保存到我的盘\",\"GUARDAR EN MI UNIDAD\":\"保存到我的盘\",\"SEARCH\":\"搜索\",\"BUSCAR\":\"搜索\",\"SEARCHING\":\"搜索中\",\"搜索中\":\"搜索中\",\"搜尋中\":\"搜索中\",\"BUSCANDO\":\"搜索中\",\"UPDATING\":\"更新中\",\"更新中\":\"更新中\",\"ACTUALIZANDO\":\"更新中\",\"Save as...\":\"另存为…\",\"另存为…\":\"另存为…\",\"另存為…\":\"另存为…\",\"Guardar como…\":\"另存为…\",\"Select a Crate or Playlist in browse view and assign it to this playlist deck.\":\"在浏览界面选择一个 Crate 或歌单，并分配给这个歌单碟机。\",\"在浏览界面选择一个 Crate 或歌单，并分配给这个歌单碟机。\":\"在浏览界面选择一个 Crate 或歌单，并分配给这个歌单碟机。\",\"在瀏覽介面選擇一個 Crate 或歌單，並指派給這個歌單碟機。\":\"在浏览界面选择一个 Crate 或歌单，并分配给这个歌单碟机。\",\"Elige un Crate o una lista en el explorador y asígnalo a este Playlist Deck.\":\"在浏览界面选择一个 Crate 或歌单，并分配给这个歌单碟机。\",\"Select device to collect saved recordings\":\"选择保存录音的设备\",\"选择保存录音的设备\":\"选择保存录音的设备\",\"選擇儲存錄音的裝置\":\"选择保存录音的设备\",\"Elige el dispositivo donde guardar las grabaciones\":\"选择保存录音的设备\",\"Shift Left\":\"左移\",\"左移\":\"左移\",\"Desplazar a la izquierda\":\"左移\",\"Shift Right\":\"右移\",\"右移\":\"右移\",\"Desplazar a la derecha\":\"右移\",\"Skip profile login\":\"跳过账号登录\",\"跳过账号登录\":\"跳过账号登录\",\"略過帳號登入\":\"跳过账号登录\",\"Omitir inicio de sesión del perfil\":\"跳过账号登录\",\"Storage Used\":\"已用空间\",\"已用空间\":\"已用空间\",\"已用空間\":\"已用空间\",\"Almacenamiento usado\":\"已用空间\",\"Stream Limit Reached\":\"已达到同时播放上限\",\"已达到同时播放上限\":\"已达到同时播放上限\",\"已達同時播放上限\":\"已达到同时播放上限\",\"Límite de streams alcanzado\":\"已达到同时播放上限\",\"Streaming quality mismatch\":\"流媒体音质不一致\",\"流媒体音质不一致\":\"流媒体音质不一致\",\"串流音質不一致\":\"流媒体音质不一致\",\"Calidad de streaming distinta\":\"流媒体音质不一致\",\"Subscription level insufficient.\":\"订阅等级不足。\",\"订阅等级不足。\":\"订阅等级不足。\",\"訂閱等級不足。\":\"订阅等级不足。\",\"Nivel de suscripción insuficiente.\":\"订阅等级不足。\",\"Tap Tempo\":\"手动打拍测速\",\"手动打拍测速\":\"手动打拍测速\",\"手動打拍測速\":\"手动打拍测速\",\"The following peripherals did not come online during boot\":\"以下外设在启动时未上线\",\"以下外设在启动时未上线\":\"以下外设在启动时未上线\",\"以下周邊裝置在開機時未上線\":\"以下外设在启动时未上线\",\"Los siguientes periféricos no se conectaron durante el arranque\":\"以下外设在启动时未上线\",\"The following track is too long and can not be downloaded.\":\"以下曲目过长，无法下载。\",\"以下曲目过长，无法下载。\":\"以下曲目过长，无法下载。\",\"以下曲目過長，無法下載。\":\"以下曲目过长，无法下载。\",\"La siguiente pista es demasiado larga y no se puede descargar.\":\"以下曲目过长，无法下载。\",\"The pairing process may require a short wait time after approval.\":\"批准后配对可能需要稍等片刻。\",\"批准后配对可能需要稍等片刻。\":\"批准后配对可能需要稍等片刻。\",\"核准後配對可能需要稍等片刻。\":\"批准后配对可能需要稍等片刻。\",\"El emparejamiento puede tardar un poco tras la aprobación.\":\"批准后配对可能需要稍等片刻。\",\"The track length for the selected quality is too long.\":\"所选音质下曲目时长过长。\",\"所选音质下曲目时长过长。\":\"所选音质下曲目时长过长。\",\"所選音質下曲目長度過長。\":\"所选音质下曲目时长过长。\",\"La pista es demasiado larga para la calidad seleccionada.\":\"所选音质下曲目时长过长。\",\"This type of list or source is not supported for use with Playlist Bank.\":\"Playlist Bank 不支持此类列表或来源。\",\"Playlist Bank 不支持此类列表或来源。\":\"Playlist Bank 不支持此类列表或来源。\",\"Playlist Bank 不支援此類清單或來源。\":\"Playlist Bank 不支持此类列表或来源。\",\"Este tipo de lista u origen no se puede usar con Playlist Bank.\":\"Playlist Bank 不支持此类列表或来源。\",\"To reduce search time, please select only fields in which you wish to search.\":\"为缩短搜索时间，请只勾选需要搜索的字段。\",\"为缩短搜索时间，请只勾选需要搜索的字段。\":\"为缩短搜索时间，请只勾选需要搜索的字段。\",\"為縮短搜尋時間，請只勾選需要搜尋的欄位。\":\"为缩短搜索时间，请只勾选需要搜索的字段。\",\"Para buscar más rápido, elige solo los campos en los que quieras buscar.\":\"为缩短搜索时间，请只勾选需要搜索的字段。\",\"To start playback, press play on deck.\":\"按碟机上的播放键开始播放。\",\"按碟机上的播放键开始播放。\":\"按碟机上的播放键开始播放。\",\"按碟機上的播放鍵開始播放。\":\"按碟机上的播放键开始播放。\",\"Para empezar, pulsa play en el deck.\":\"按碟机上的播放键开始播放。\",\"Touch and hold the Engine DJ logo to turn on\":\"长按 Engine DJ 标志开机\",\"长按 Engine DJ 标志开机\":\"长按 Engine DJ 标志开机\",\"長按 Engine DJ 標誌開機\":\"长按 Engine DJ 标志开机\",\"Mantén pulsado el logo de Engine DJ para encender\":\"长按 Engine DJ 标志开机\",\"Track Too Long\":\"曲目过长\",\"曲目过长\":\"曲目过长\",\"曲目過長\":\"曲目过长\",\"Pista demasiado larga\":\"曲目过长\",\"Tracks may be hidden by Match\":\"部分曲目可能被 Match 隐藏\",\"部分曲目可能被 Match 隐藏\":\"部分曲目可能被 Match 隐藏\",\"部分曲目可能被 Match 隱藏\":\"部分曲目可能被 Match 隐藏\",\"Match puede estar ocultando pistas\":\"部分曲目可能被 Match 隐藏\",\"Update To Latest Database\":\"更新到最新数据库\",\"更新到最新数据库\":\"更新到最新数据库\",\"更新到最新資料庫\":\"更新到最新数据库\",\"Actualizar a la última base de datos\":\"更新到最新数据库\",\"Using a web browser on your mobile device or computer, please go to:\":\"请在手机或电脑的浏览器中打开：\",\"请在手机或电脑的浏览器中打开：\":\"请在手机或电脑的浏览器中打开：\",\"請在手機或電腦的瀏覽器中開啟：\":\"请在手机或电脑的浏览器中打开：\",\"Desde el navegador de tu móvil u ordenador, ve a:\":\"请在手机或电脑的浏览器中打开：\",\"Visit\":\"访问\",\"访问\":\"访问\",\"造訪\":\"访问\",\"Visita\":\"访问\",\"WAITING FOR \":\"等待 \",\"等待 \":\"等待 \",\"ESPERANDO A \":\"等待 \",\"Warning\":\"警告\",\"警告\":\"警告\",\"Aviso\":\"警告\",\"Welcome to Engine DJ\":\"欢迎使用 Engine DJ\",\"欢迎使用 Engine DJ\":\"欢迎使用 Engine DJ\",\"歡迎使用 Engine DJ\":\"欢迎使用 Engine DJ\",\"Te damos la bienvenida a Engine DJ\":\"欢迎使用 Engine DJ\",\"Would you like to stop the current download to load this new track?\":\"要停止当前下载并加载这首新曲目吗？\",\"要停止当前下载并加载这首新曲目吗？\":\"要停止当前下载并加载这首新曲目吗？\",\"要停止目前下載並載入這首新曲目嗎？\":\"要停止当前下载并加载这首新曲目吗？\",\"¿Quieres detener la descarga actual para cargar esta pista nueva?\":\"要停止当前下载并加载这首新曲目吗？\",\"Your recording was saved to the destination\":\"录音已保存到目标位置\",\"录音已保存到目标位置\":\"录音已保存到目标位置\",\"錄音已儲存到目標位置\":\"录音已保存到目标位置\",\"Tu grabación se ha guardado en el destino\":\"录音已保存到目标位置\",\"and use the code below to activate this device.\":\"并输入下面的代码激活这台设备。\",\"并输入下面的代码激活这台设备。\":\"并输入下面的代码激活这台设备。\",\"並輸入下方的代碼啟用這台裝置。\":\"并输入下面的代码激活这台设备。\",\"e introduce el código de abajo para activar este dispositivo.\":\"并输入下面的代码激活这台设备。\",\"High-speed SD card\":\"高速 SD 卡模式\",\"高速 SD 卡模式\":\"高速 SD 卡模式\",\"Tarjeta SD de alta velocidad\":\"高速 SD 卡模式\",\"Experimental: faster SD card reading (about 2x). Turn off if the SD card is not recognised.\":\"实验性：加快 SD 卡读取速度（约 2 倍）。若无法识别 SD 卡请关闭。\",\"实验性：加快 SD 卡读取速度（约 2 倍）。若无法识别 SD 卡请关闭。\":\"实验性：加快 SD 卡读取速度（约 2 倍）。若无法识别 SD 卡请关闭。\",\"實驗性：加快 SD 卡讀取速度（約 2 倍）。若無法辨識 SD 卡請關閉。\":\"实验性：加快 SD 卡读取速度（约 2 倍）。若无法识别 SD 卡请关闭。\",\"Experimental: lectura más rápida de tarjetas SD (aprox. 2x). Desactívalo si no se reconoce la tarjeta SD.\":\"实验性：加快 SD 卡读取速度（约 2 倍）。若无法识别 SD 卡请关闭。\",\"Applies at next start or SD insert\":\"将在下次启动或重新插入 SD 卡时生效\",\"将在下次启动或重新插入 SD 卡时生效\":\"将在下次启动或重新插入 SD 卡时生效\",\"將在下次啟動或重新插入 SD 卡時生效\":\"将在下次启动或重新插入 SD 卡时生效\",\"Se aplicará al próximo inicio o al insertar la tarjeta SD\":\"将在下次启动或重新插入 SD 卡时生效\",\"Remote access\":\"远程访问\",\"远程访问\":\"远程访问\",\"遠端存取\":\"远程访问\",\"Acceso remoto\":\"远程访问\",\"Scan to open the console\":\"扫码打开控制台\",\"扫码打开控制台\":\"扫码打开控制台\",\"掃碼開啟控制台\":\"扫码打开控制台\",\"Escanea para abrir la consola\":\"扫码打开控制台\",\"Scan the QR code at the bottom of About / Update to open the console\":\"可在「关于 / 更新」最下方扫码进入控制台\",\"可在「关于 / 更新」最下方扫码进入控制台\":\"可在「关于 / 更新」最下方扫码进入控制台\",\"可在「關於 / 更新」最下方掃碼進入控制台\":\"可在「关于 / 更新」最下方扫码进入控制台\",\"Escanea el código QR al final de Acerca de / Actualizar para abrir la consola\":\"可在「关于 / 更新」最下方扫码进入控制台\",\"Starting…\":\"正在启动…\",\"正在启动…\":\"正在启动…\",\"正在啟動…\":\"正在启动…\",\"Iniciando…\":\"正在启动…\",\"Error\":\"错误\",\"错误\":\"错误\",\"錯誤\":\"错误\"}", "zh-Hant": "{\"24 Hour Clock\":\"24 小時制\",\"24 小时制\":\"24 小時制\",\"24 小時制\":\"24 小時制\",\"Reloj de 24 horas\":\"24 小時制\",\"4-Deck Waveform\":\"四軌波形顯示\",\"四轨波形显示\":\"四軌波形顯示\",\"四軌波形顯示\":\"四軌波形顯示\",\"Forma de onda de 4 decks\":\"四軌波形顯示\",\"About / Update\":\"關於 / 更新\",\"关于 / 更新\":\"關於 / 更新\",\"關於 / 更新\":\"關於 / 更新\",\"Acerca de / Actualizar\":\"關於 / 更新\",\"Account\":\"帳號\",\"账号\":\"帳號\",\"帳號\":\"帳號\",\"Cuenta\":\"帳號\",\"Added\":\"新增日期\",\"添加日期\":\"新增日期\",\"新增日期\":\"新增日期\",\"Añadido\":\"新增日期\",\"Album\":\"專輯\",\"专辑\":\"專輯\",\"專輯\":\"專輯\",\"Álbum\":\"專輯\",\"Are you sure you want to log out of your Engine DJ Profile?\":\"確定要登出 Engine DJ 帳號嗎？\",\"确定要退出 Engine DJ 账号吗？\":\"確定要登出 Engine DJ 帳號嗎？\",\"確定要登出 Engine DJ 帳號嗎？\":\"確定要登出 Engine DJ 帳號嗎？\",\"¿Seguro que deseas cerrar sesión de tu perfil Engine DJ?\":\"確定要登出 Engine DJ 帳號嗎？\",\"Assign Input to\":\"輸入分配到\",\"输入分配到\":\"輸入分配到\",\"輸入分配到\":\"輸入分配到\",\"Asignar entrada a\":\"輸入分配到\",\"Attenuation\":\"衰減\",\"衰减\":\"衰減\",\"衰減\":\"衰減\",\"Atenuación\":\"衰減\",\"Auto Connect\":\"自動連線\",\"自动连接\":\"自動連線\",\"自動連線\":\"自動連線\",\"Conexión automática\":\"自動連線\",\"Bass\":\"低音\",\"低音\":\"低音\",\"Graves\":\"低音\",\"Battery Charging\":\"電池充電中\",\"电池充电中\":\"電池充電中\",\"電池充電中\":\"電池充電中\",\"Cargando batería\":\"電池充電中\",\"Battery Power\":\"電池供電\",\"电池供电\":\"電池供電\",\"電池供電\":\"電池供電\",\"Alimentación por batería\":\"電池供電\",\"Battery level is low\":\"電池電量低\",\"电池电量低\":\"電池電量低\",\"電池電量低\":\"電池電量低\",\"Nivel de batería bajo\":\"電池電量低\",\"Beat Grid Edit\":\"節拍網格編輯\",\"节拍网格编辑\":\"節拍網格編輯\",\"節拍網格編輯\":\"節拍網格編輯\",\"Editar Beat Grid\":\"節拍網格編輯\",\"Bluetooth\":\"藍牙\",\"蓝牙\":\"藍牙\",\"藍牙\":\"藍牙\",\"Bluetooth Device Volume\":\"藍牙裝置音量\",\"蓝牙设备音量\":\"藍牙裝置音量\",\"藍牙裝置音量\":\"藍牙裝置音量\",\"Volumen Bluetooth\":\"藍牙裝置音量\",\"BPM Decimals\":\"BPM 小數位數\",\"BPM 小数位数\":\"BPM 小數位數\",\"BPM 小數位數\":\"BPM 小數位數\",\"Decimales de BPM\":\"BPM 小數位數\",\"BPM Filter Tolerance\":\"BPM 篩選容差\",\"BPM 筛选容差\":\"BPM 篩選容差\",\"BPM 篩選容差\":\"BPM 篩選容差\",\"Tolerancia de filtro BPM\":\"BPM 篩選容差\",\"BPM Range\":\"BPM 範圍\",\"BPM 范围\":\"BPM 範圍\",\"BPM 範圍\":\"BPM 範圍\",\"Rango de BPM\":\"BPM 範圍\",\"CANCEL\":\"取消\",\"取消\":\"取消\",\"CANCELAR\":\"取消\",\"CLEAR\":\"清除\",\"清除\":\"清除\",\"BORRAR\":\"清除\",\"CLOSE\":\"關閉\",\"关闭\":\"關閉\",\"關閉\":\"關閉\",\"CERRAR\":\"關閉\",\"Calibrate\":\"校準\",\"校准\":\"校準\",\"校準\":\"校準\",\"Calibrar\":\"校準\",\"Calibrate Crossfader\":\"校準交叉推桿\",\"校准交叉推子\":\"校準交叉推桿\",\"校準交叉推桿\":\"校準交叉推桿\",\"Calibrar crossfader\":\"校準交叉推桿\",\"Calibrating platter touch sensitivity\":\"正在校準轉盤觸控靈敏度\",\"正在校准转盘触摸灵敏度\":\"正在校準轉盤觸控靈敏度\",\"正在校準轉盤觸控靈敏度\":\"正在校準轉盤觸控靈敏度\",\"Calibrando sensibilidad táctil del plato\":\"正在校準轉盤觸控靈敏度\",\"Cancel\":\"取消\",\"Cancelar\":\"取消\",\"Change Storage Device\":\"更換儲存裝置\",\"更换存储设备\":\"更換儲存裝置\",\"更換儲存裝置\":\"更換儲存裝置\",\"Cambiar dispositivo de almacenamiento\":\"更換儲存裝置\",\"Clear Database\":\"清空資料庫\",\"清空数据库\":\"清空資料庫\",\"清空資料庫\":\"清空資料庫\",\"Borrar base de datos\":\"清空資料庫\",\"Clear Prepare list?\":\"清空準備清單？\",\"清空准备列表？\":\"清空準備清單？\",\"清空準備清單？\":\"清空準備清單？\",\"¿Borrar lista de preparación?\":\"清空準備清單？\",\"Clear Waveform/Cue/Loop data\":\"清除波形/Cue/Loop 資料\",\"清除波形/Cue/Loop 数据\":\"清除波形/Cue/Loop 資料\",\"清除波形/Cue/Loop 資料\":\"清除波形/Cue/Loop 資料\",\"Borrar datos de forma de onda/Cue/Loop\":\"清除波形/Cue/Loop 資料\",\"Close\":\"關閉\",\"Cerrar\":\"關閉\",\"Cloud\":\"雲端\",\"云端\":\"雲端\",\"雲端\":\"雲端\",\"Nube\":\"雲端\",\"Collection\":\"曲庫\",\"曲库\":\"曲庫\",\"曲庫\":\"曲庫\",\"Colección\":\"曲庫\",\"Comment\":\"備註\",\"备注\":\"備註\",\"備註\":\"備註\",\"Comentario\":\"備註\",\"Computer Mode\":\"電腦模式\",\"电脑模式\":\"電腦模式\",\"電腦模式\":\"電腦模式\",\"Modo ordenador\":\"電腦模式\",\"Confirm\":\"確認\",\"确认\":\"確認\",\"確認\":\"確認\",\"Confirmar\":\"確認\",\"Connect New Sources\":\"連接新來源\",\"连接新来源\":\"連接新來源\",\"連接新來源\":\"連接新來源\",\"Conectar nuevas fuentes\":\"連接新來源\",\"Connection\":\"連線\",\"连接\":\"連線\",\"連線\":\"連線\",\"Conexión\":\"連線\",\"Continue\":\"連續播放\",\"连续播放\":\"連續播放\",\"連續播放\":\"連續播放\",\"Continuar\":\"連續播放\",\"Cue Solo Mode\":\"Cue 獨聽模式\",\"Cue 独听模式\":\"Cue 獨聽模式\",\"Cue 獨聽模式\":\"Cue 獨聽模式\",\"Modo Cue Solo\":\"Cue 獨聽模式\",\"Current\":\"目前\",\"当前\":\"目前\",\"目前\":\"目前\",\"Actual\":\"目前\",\"Database is up to date.\":\"資料庫已是最新。\",\"数据库已是最新。\":\"資料庫已是最新。\",\"資料庫已是最新。\":\"資料庫已是最新。\",\"La base de datos está actualizada.\":\"資料庫已是最新。\",\"Database not found.\":\"找不到資料庫。\",\"未找到数据库。\":\"找不到資料庫。\",\"找不到資料庫。\":\"找不到資料庫。\",\"Base de datos no encontrada.\":\"找不到資料庫。\",\"Date\":\"日期\",\"日期\":\"日期\",\"Fecha\":\"日期\",\"Day Mode\":\"日間模式\",\"日间模式\":\"日間模式\",\"日間模式\":\"日間模式\",\"Modo día\":\"日間模式\",\"Decks\":\"碟機\",\"碟机\":\"碟機\",\"碟機\":\"碟機\",\"Decrease BPM\":\"降低 BPM\",\"降低 BPM\":\"降低 BPM\",\"Disminuir BPM\":\"降低 BPM\",\"Default Beat Jump Size\":\"預設節拍跳躍長度\",\"默认节拍跳跃长度\":\"預設節拍跳躍長度\",\"預設節拍跳躍長度\":\"預設節拍跳躍長度\",\"Tamaño de beat jump inicial\":\"預設節拍跳躍長度\",\"Default Loop Size\":\"預設 Loop 長度\",\"默认 Loop 长度\":\"預設 Loop 長度\",\"預設 Loop 長度\":\"預設 Loop 長度\",\"Tamaño de loop inicial\":\"預設 Loop 長度\",\"Default Scratch Mode\":\"預設刷碟模式\",\"默认搓碟模式\":\"預設刷碟模式\",\"預設刷碟模式\":\"預設刷碟模式\",\"Modo scratch predeterminado\":\"預設刷碟模式\",\"Default Speed Range\":\"預設變速範圍\",\"默认变速范围\":\"預設變速範圍\",\"預設變速範圍\":\"預設變速範圍\",\"Rango de velocidad predeterminado\":\"預設變速範圍\",\"Device\":\"裝置\",\"设备\":\"裝置\",\"裝置\":\"裝置\",\"Dispositivo\":\"裝置\",\"Device Storage\":\"裝置儲存\",\"设备存储\":\"裝置儲存\",\"裝置儲存\":\"裝置儲存\",\"Almacenamiento del dispositivo\":\"裝置儲存\",\"Devices\":\"裝置\",\"Dispositivos\":\"裝置\",\"Display Album Art\":\"顯示專輯封面\",\"显示专辑封面\":\"顯示專輯封面\",\"顯示專輯封面\":\"顯示專輯封面\",\"Mostrar carátula\":\"顯示專輯封面\",\"Done\":\"完成\",\"完成\":\"完成\",\"Hecho\":\"完成\",\"DONE\":\"完成\",\"HECHO\":\"完成\",\"Double BPM\":\"BPM 加倍\",\"BPM 翻倍\":\"BPM 加倍\",\"BPM 加倍\":\"BPM 加倍\",\"Doble de BPM\":\"BPM 加倍\",\"Download in progress\":\"正在下載\",\"正在下载\":\"正在下載\",\"正在下載\":\"正在下載\",\"Descarga en curso\":\"正在下載\",\"Download Interrupted\":\"下載已中斷\",\"下载已中断\":\"下載已中斷\",\"下載已中斷\":\"下載已中斷\",\"Descarga interrumpida\":\"下載已中斷\",\"Eject\":\"退出\",\"弹出\":\"退出\",\"退出\":\"退出\",\"Expulsar\":\"退出\",\"Eject anyway\":\"仍然退出\",\"仍然弹出\":\"仍然退出\",\"仍然退出\":\"仍然退出\",\"Expulsar de todos modos\":\"仍然退出\",\"Eject track\":\"卸載曲目\",\"卸载曲目\":\"卸載曲目\",\"卸載曲目\":\"卸載曲目\",\"Expulsar pista\":\"卸載曲目\",\"Enabled\":\"已啟用\",\"已启用\":\"已啟用\",\"已啟用\":\"已啟用\",\"Habilitado\":\"已啟用\",\"Encoder Behavior\":\"旋鈕行為\",\"旋钮行为\":\"旋鈕行為\",\"旋鈕行為\":\"旋鈕行為\",\"Comportamiento del selector\":\"旋鈕行為\",\"Engine Lighting\":\"Engine 燈光\",\"Engine 灯光\":\"Engine 燈光\",\"Engine 燈光\":\"Engine 燈光\",\"Iluminación Engine\":\"Engine 燈光\",\"Factory Reset\":\"恢復原廠設定\",\"恢复出厂设置\":\"恢復原廠設定\",\"恢復原廠設定\":\"恢復原廠設定\",\"Restablecer a fábrica\":\"恢復原廠設定\",\"Failed to load track\":\"曲目載入失敗\",\"曲目加载失败\":\"曲目載入失敗\",\"曲目載入失敗\":\"曲目載入失敗\",\"Error al cargar la pista\":\"曲目載入失敗\",\"Features\":\"功能\",\"功能\":\"功能\",\"Funciones\":\"功能\",\"Fetching more content..\":\"正在載入更多內容…\",\"正在加载更多内容…\":\"正在載入更多內容…\",\"正在載入更多內容…\":\"正在載入更多內容…\",\"Cargando más contenido…\":\"正在載入更多內容…\",\"Fetching more tracks...\":\"正在載入更多曲目…\",\"正在加载更多曲目…\":\"正在載入更多曲目…\",\"正在載入更多曲目…\":\"正在載入更多曲目…\",\"Cargando más pistas…\":\"正在載入更多曲目…\",\"Fetching...\":\"正在載入…\",\"正在加载…\":\"正在載入…\",\"正在載入…\":\"正在載入…\",\"Cargando…\":\"載入中…\",\"File Type\":\"檔案類型\",\"文件类型\":\"檔案類型\",\"檔案類型\":\"檔案類型\",\"Tipo de archivo\":\"檔案類型\",\"File unavailable.\":\"檔案無法使用。\",\"文件不可用。\":\"檔案無法使用。\",\"檔案無法使用。\":\"檔案無法使用。\",\"Archivo no disponible.\":\"檔案無法使用。\",\"Files\":\"檔案\",\"文件\":\"檔案\",\"檔案\":\"檔案\",\"Archivos\":\"檔案\",\"Filters\":\"篩選\",\"筛选\":\"篩選\",\"篩選\":\"篩選\",\"Filtros\":\"篩選\",\"Firmware Update Mode\":\"韌體更新模式\",\"固件更新模式\":\"韌體更新模式\",\"韌體更新模式\":\"韌體更新模式\",\"Modo de actualización de firmware\":\"韌體更新模式\",\"Folder\":\"資料夾\",\"文件夹\":\"資料夾\",\"資料夾\":\"資料夾\",\"Carpeta\":\"資料夾\",\"Force\":\"強制\",\"强制\":\"強制\",\"強制\":\"強制\",\"Forzar\":\"強制\",\"General Settings\":\"一般設定\",\"常规设置\":\"一般設定\",\"一般設定\":\"一般設定\",\"Ajustes generales\":\"一般設定\",\"Genre\":\"曲風\",\"流派\":\"曲風\",\"曲風\":\"曲風\",\"Género\":\"曲風\",\"Half BPM\":\"BPM 減半\",\"BPM 减半\":\"BPM 減半\",\"BPM 減半\":\"BPM 減半\",\"Mitad de BPM\":\"BPM 減半\",\"Headphone Gain\":\"耳機增益\",\"耳机增益\":\"耳機增益\",\"耳機增益\":\"耳機增益\",\"Ganancia de auriculares\":\"耳機增益\",\"Hide Played\":\"隱藏已播放\",\"隐藏已播放\":\"隱藏已播放\",\"隱藏已播放\":\"隱藏已播放\",\"Ocultar reproducidas\":\"隱藏已播放\",\"Hide Title/Artist\":\"隱藏歌名/歌手\",\"隐藏歌名/歌手\":\"隱藏歌名/歌手\",\"隱藏歌名/歌手\":\"隱藏歌名/歌手\",\"Ocultar título/artista\":\"隱藏歌名/歌手\",\"History\":\"歷史紀錄\",\"历史记录\":\"歷史紀錄\",\"歷史紀錄\":\"歷史紀錄\",\"Historial\":\"歷史紀錄\",\"Ignore\":\"忽略\",\"忽略\":\"忽略\",\"Ignorar\":\"忽略\",\"Import\":\"匯入\",\"导入\":\"匯入\",\"匯入\":\"匯入\",\"Importar\":\"匯入\",\"Increase BPM\":\"提高 BPM\",\"提高 BPM\":\"提高 BPM\",\"Aumentar BPM\":\"提高 BPM\",\"Info\":\"資訊\",\"信息\":\"資訊\",\"資訊\":\"資訊\",\"Join\":\"加入\",\"加入\":\"加入\",\"Conectar\":\"加入\",\"Key\":\"調性\",\"调性\":\"調性\",\"調性\":\"調性\",\"Tonalidad\":\"調性\",\"Key Adjust\":\"調性調整\",\"调性调整\":\"調性調整\",\"調性調整\":\"調性調整\",\"Ajuste de tonalidad\":\"調性調整\",\"Key Filter\":\"調性篩選\",\"调性筛选\":\"調性篩選\",\"調性篩選\":\"調性篩選\",\"Filtro de tonalidad\":\"調性篩選\",\"Key Notation\":\"調性記法\",\"调性记法\":\"調性記法\",\"調性記法\":\"調性記法\",\"Notación de tonalidad\":\"調性記法\",\"Key Sync Mode\":\"調性同步模式\",\"调性同步模式\":\"調性同步模式\",\"調性同步模式\":\"調性同步模式\",\"Modo Key Sync\":\"調性同步模式\",\"LOG IN\":\"登入\",\"登录\":\"登入\",\"登入\":\"登入\",\"INICIAR SESIÓN\":\"登入\",\"LOG OUT\":\"登出\",\"退出登录\":\"登出\",\"登出\":\"登出\",\"CERRAR SESIÓN\":\"登出\",\"Label\":\"廠牌\",\"厂牌\":\"廠牌\",\"廠牌\":\"廠牌\",\"Sello\":\"廠牌\",\"Large\":\"大\",\"大\":\"大\",\"Grande\":\"大\",\"Legal\":\"法律資訊\",\"法律信息\":\"法律資訊\",\"法律資訊\":\"法律資訊\",\"Lighting\":\"燈光\",\"灯光\":\"燈光\",\"燈光\":\"燈光\",\"Iluminación\":\"燈光\",\"Live Stream\":\"直播推流\",\"直播推流\":\"直播推流\",\"Transmisión en directo\":\"直播推流\",\"Lock Playing Deck\":\"鎖定播放中的碟機\",\"锁定播放中的碟机\":\"鎖定播放中的碟機\",\"鎖定播放中的碟機\":\"鎖定播放中的碟機\",\"Bloquear deck en reproducción\":\"鎖定播放中的碟機\",\"Log In\":\"登入\",\"Iniciar sesión\":\"登入\",\"Logged Out\":\"已登出\",\"已退出登录\":\"已登出\",\"已登出\":\"已登出\",\"Sesión cerrada\":\"已登出\",\"Login Failed\":\"登入失敗\",\"登录失败\":\"登入失敗\",\"登入失敗\":\"登入失敗\",\"Error de inicio de sesión\":\"登入失敗\",\"Lost Connection\":\"連線已中斷\",\"连接已断开\":\"連線已中斷\",\"連線已中斷\":\"連線已中斷\",\"Conexión perdida\":\"連線已中斷\",\"Maintain Play State on Load\":\"載入時保持播放狀態\",\"加载时保持播放状态\":\"載入時保持播放狀態\",\"載入時保持播放狀態\":\"載入時保持播放狀態\",\"Mantener estado de reproducción al cargar\":\"載入時保持播放狀態\",\"Match to Deck\":\"比對到碟機\",\"匹配到碟机\":\"比對到碟機\",\"比對到碟機\":\"比對到碟機\",\"Igualar al deck\":\"比對到碟機\",\"Mid\":\"中\",\"中\":\"中\",\"Medios\":\"中\",\"Mixer\":\"混音器\",\"混音台\":\"混音器\",\"混音器\":\"混音器\",\"Mezclador\":\"混音器\",\"Motorized Platter Start\":\"電動轉盤啟動\",\"电动转盘启动\":\"電動轉盤啟動\",\"電動轉盤啟動\":\"電動轉盤啟動\",\"Arranque del plato motorizado\":\"電動轉盤啟動\",\"Name\":\"名稱\",\"名称\":\"名稱\",\"名稱\":\"名稱\",\"Nombre\":\"名稱\",\"Needle Lock\":\"唱針鎖定\",\"唱针锁定\":\"唱針鎖定\",\"唱針鎖定\":\"唱針鎖定\",\"Bloqueo de aguja\":\"唱針鎖定\",\"Network\":\"網路\",\"网络\":\"網路\",\"網路\":\"網路\",\"Red\":\"網路\",\"New features available\":\"有新功能可用\",\"有新功能可用\":\"有新功能可用\",\"Nuevas funciones disponibles\":\"有新功能可用\",\"No Files Found\":\"找不到檔案\",\"未找到文件\":\"找不到檔案\",\"找不到檔案\":\"找不到檔案\",\"No se encontraron archivos\":\"找不到檔案\",\"No History Lists Found\":\"找不到歷史清單\",\"未找到历史列表\":\"找不到歷史清單\",\"找不到歷史清單\":\"找不到歷史清單\",\"No se encontraron listas de historial\":\"找不到歷史清單\",\"No Playlists Found\":\"找不到歌單\",\"未找到歌单\":\"找不到歌單\",\"找不到歌單\":\"找不到歌單\",\"No se encontraron listas de reproducción\":\"找不到歌單\",\"No Search Results\":\"沒有搜尋結果\",\"无搜索结果\":\"沒有搜尋結果\",\"沒有搜尋結果\":\"沒有搜尋結果\",\"Sin resultados de búsqueda\":\"沒有搜尋結果\",\"No Tracks Found\":\"找不到曲目\",\"未找到曲目\":\"找不到曲目\",\"找不到曲目\":\"找不到曲目\",\"No se encontraron pistas\":\"找不到曲目\",\"No tracks on this folder level.\\\\nTracks may be contained in subfolders.\":\"此資料夾層級沒有曲目。\\\\n曲目可能在子資料夾中。\",\"此文件夹层级没有曲目。\\\\n曲目可能在子文件夹中。\":\"此資料夾層級沒有曲目。\\\\n曲目可能在子資料夾中。\",\"此資料夾層級沒有曲目。\\\\n曲目可能在子資料夾中。\":\"此資料夾層級沒有曲目。\\\\n曲目可能在子資料夾中。\",\"No hay pistas en este nivel de carpeta.\\\\nLas pistas pueden estar en subcarpetas.\":\"此資料夾層級沒有曲目。\\\\n曲目可能在子資料夾中。\",\"Select a year or month folder, or a history list to view history content.\":\"選擇年份或月份資料夾，或歷史紀錄清單，以查看歷史內容。\",\"选择年份或月份文件夹，或历史记录列表，以查看历史内容。\":\"選擇年份或月份資料夾，或歷史紀錄清單，以查看歷史內容。\",\"選擇年份或月份資料夾，或歷史紀錄清單，以查看歷史內容。\":\"選擇年份或月份資料夾，或歷史紀錄清單，以查看歷史內容。\",\"Selecciona una carpeta de año o mes, o una lista del historial, para ver su contenido.\":\"選擇年份或月份資料夾，或歷史紀錄清單，以查看歷史內容。\",\"No connection\":\"沒有連線\",\"无连接\":\"沒有連線\",\"沒有連線\":\"沒有連線\",\"Sin conexión\":\"沒有連線\",\"No network connection was detected.\":\"未偵測到網路連線。\",\"未检测到网络连接。\":\"未偵測到網路連線。\",\"未偵測到網路連線。\":\"未偵測到網路連線。\",\"No se detectó ninguna conexión de red.\":\"未偵測到網路連線。\",\"Not Enough Disk Space\":\"磁碟空間不足\",\"磁盘空间不足\":\"磁碟空間不足\",\"磁碟空間不足\":\"磁碟空間不足\",\"Espacio insuficiente en disco\":\"磁碟空間不足\",\"Nudge Sensitivity\":\"微調靈敏度\",\"微调灵敏度\":\"微調靈敏度\",\"微調靈敏度\":\"微調靈敏度\",\"Sensibilidad de nudge\":\"微調靈敏度\",\"Ok\":\"確定\",\"确定\":\"確定\",\"確定\":\"確定\",\"Aceptar\":\"確定\",\"On Air Mode\":\"On Air 模式\",\"On Air 模式\":\"On Air 模式\",\"Modo On Air\":\"On Air 模式\",\"Open\":\"開啟\",\"打开\":\"開啟\",\"開啟\":\"開啟\",\"Abrir\":\"開啟\",\"Other\":\"其他\",\"其他\":\"其他\",\"Otros\":\"其他\",\"Output Equalizer\":\"輸出等化器\",\"输出均衡器\":\"輸出等化器\",\"輸出等化器\":\"輸出等化器\",\"Ecualizador de salida\":\"輸出等化器\",\"Pad Lock\":\"打擊墊鎖定\",\"打击垫锁定\":\"打擊墊鎖定\",\"打擊墊鎖定\":\"打擊墊鎖定\",\"Bloqueo de pads\":\"打擊墊鎖定\",\"Pairing Failed\":\"配對失敗\",\"配对失败\":\"配對失敗\",\"配對失敗\":\"配對失敗\",\"Error de emparejamiento\":\"配對失敗\",\"Password\":\"密碼\",\"密码\":\"密碼\",\"密碼\":\"密碼\",\"Contraseña\":\"密碼\",\"Paused\":\"已暫停\",\"已暂停\":\"已暫停\",\"已暫停\":\"已暫停\",\"En pausa\":\"已暫停\",\"Paused Hot Cue Behavior\":\"暫停時 Hot Cue 行為\",\"暂停时 Hot Cue 行为\":\"暫停時 Hot Cue 行為\",\"暫停時 Hot Cue 行為\":\"暫停時 Hot Cue 行為\",\"Comportamiento de Hot Cue en pausa\":\"暫停時 Hot Cue 行為\",\"Paused Saved Loop Behavior\":\"暫停時 Saved Loop 行為\",\"暂停时 Saved Loop 行为\":\"暫停時 Saved Loop 行為\",\"暫停時 Saved Loop 行為\":\"暫停時 Saved Loop 行為\",\"Comportamiento de Saved Loop en pausa\":\"暫停時 Saved Loop 行為\",\"Performance Pads\":\"演奏打擊墊\",\"演奏打击垫\":\"演奏打擊墊\",\"演奏打擊墊\":\"演奏打擊墊\",\"Pads de actuación\":\"演奏打擊墊\",\"Pitch Bend Behavior\":\"變速微調行為\",\"变速微调行为\":\"變速微調行為\",\"變速微調行為\":\"變速微調行為\",\"Comportamiento de Pitch Bend\":\"變速微調行為\",\"Pitch Control Type\":\"變速鍵功能\",\"变速键功能\":\"變速鍵功能\",\"變速鍵功能\":\"變速鍵功能\",\"Tipo de control de pitch\":\"變速鍵功能\",\"Pitch Range\":\"變速範圍\",\"变速范围\":\"變速範圍\",\"變速範圍\":\"變速範圍\",\"Rango de pitch\":\"變速範圍\",\"Platter Touch Sensitivity\":\"轉盤觸控靈敏度\",\"转盘触摸灵敏度\":\"轉盤觸控靈敏度\",\"轉盤觸控靈敏度\":\"轉盤觸控靈敏度\",\"Sensibilidad táctil del plato\":\"轉盤觸控靈敏度\",\"Player #\":\"碟機編號 #\",\"碟机编号 #\":\"碟機編號 #\",\"碟機編號 #\":\"碟機編號 #\",\"Reproductor #\":\"碟機編號 #\",\"Playhead Position\":\"播放頭位置\",\"播放头位置\":\"播放頭位置\",\"播放頭位置\":\"播放頭位置\",\"Posición del cabezal\":\"播放頭位置\",\"Playlists\":\"歌單\",\"歌单\":\"歌單\",\"歌單\":\"歌單\",\"Listas\":\"歌單\",\"Please check your internet connection.\":\"請檢查網路連線。\",\"请检查网络连接。\":\"請檢查網路連線。\",\"請檢查網路連線。\":\"請檢查網路連線。\",\"Comprueba tu conexión a internet.\":\"請檢查網路連線。\",\"Please wait...\":\"請稍候…\",\"请稍候…\":\"請稍候…\",\"請稍候…\":\"請稍候…\",\"Espera, por favor…\":\"請稍候…\",\"Preview Volume\":\"預覽音量\",\"预览音量\":\"預覽音量\",\"預覽音量\":\"預覽音量\",\"Volumen de preescucha\":\"預覽音量\",\"Quantize\":\"量化\",\"量化\":\"量化\",\"Cuantización\":\"量化\",\"RESET\":\"重設\",\"重置\":\"重設\",\"重設\":\"重設\",\"RESTABLECER\":\"重設\",\"Read-only\":\"唯讀\",\"只读\":\"唯讀\",\"唯讀\":\"唯讀\",\"Solo lectura\":\"唯讀\",\"Reboot\":\"重新開機\",\"重启\":\"重新啟動\",\"重新開機\":\"重新開機\",\"Reiniciar\":\"重新啟動\",\"Record\":\"錄音\",\"录音\":\"錄音\",\"錄音\":\"錄音\",\"Grabar\":\"錄音\",\"Recording\":\"錄音\",\"Grabación\":\"錄音\",\"Recording Gain\":\"錄音增益\",\"录音增益\":\"錄音增益\",\"錄音增益\":\"錄音增益\",\"Ganancia de grabación\":\"錄音增益\",\"Reload\":\"重新載入\",\"重新加载\":\"重新載入\",\"重新載入\":\"重新載入\",\"Recargar\":\"重新載入\",\"Remind Later\":\"稍後提醒\",\"稍后提醒\":\"稍後提醒\",\"稍後提醒\":\"稍後提醒\",\"Recordar más tarde\":\"稍後提醒\",\"Reset\":\"重設\",\"Restablecer\":\"重設\",\"Reset Current View\":\"重設目前視圖\",\"重置当前视图\":\"重設目前視圖\",\"重設目前視圖\":\"重設目前視圖\",\"Restablecer vista actual\":\"重設目前視圖\",\"Save View\":\"儲存視圖\",\"保存视图\":\"儲存視圖\",\"儲存視圖\":\"儲存視圖\",\"Guardar vista\":\"儲存視圖\",\"Reset Played Tracks\":\"重設已播放曲目\",\"重置已播放曲目\":\"重設已播放曲目\",\"重設已播放曲目\":\"重設已播放曲目\",\"Restablecer pistas reproducidas\":\"重設已播放曲目\",\"Reset to Defaults\":\"恢復預設\",\"恢复默认\":\"恢復預設\",\"恢復預設\":\"恢復預設\",\"Restablecer predeterminados\":\"恢復預設\",\"Restart\":\"重新啟動\",\"重新啟動\":\"重新啟動\",\"RGB Waveform Creation\":\"產生 RGB 波形\",\"生成 RGB 波形\":\"產生 RGB 波形\",\"產生 RGB 波形\":\"產生 RGB 波形\",\"Creación de forma de onda RGB\":\"產生 RGB 波形\",\"RGB Waveforms and Track Overviews will be built when loading to deck.\":\"RGB 波形和曲目概覽會在載入碟機時產生。\",\"RGB 波形和曲目概览会在加载到碟机时生成。\":\"RGB 波形和曲目概覽會在載入碟機時產生。\",\"RGB 波形和曲目概覽會在載入碟機時產生。\":\"RGB 波形和曲目概覽會在載入碟機時產生。\",\"Las formas de onda RGB y resúmenes de pista se generarán al cargar en el deck.\":\"RGB 波形和曲目概覽會在載入碟機時產生。\",\"SELECT\":\"選擇\",\"选择\":\"選擇\",\"選擇\":\"選擇\",\"SELECCIONAR\":\"選擇\",\"Sampler Output\":\"取樣器輸出\",\"采样器输出\":\"取樣器輸出\",\"取樣器輸出\":\"取樣器輸出\",\"Salida del sampler\":\"取樣器輸出\",\"Sampler Volume\":\"取樣器音量\",\"采样器音量\":\"取樣器音量\",\"取樣器音量\":\"取樣器音量\",\"Volumen del sampler\":\"取樣器音量\",\"Saved Loop Behavior\":\"Saved Loop 行為\",\"Saved Loop 行为\":\"Saved Loop 行為\",\"Saved Loop 行為\":\"Saved Loop 行為\",\"Comportamiento de Saved Loop\":\"Saved Loop 行為\",\"Screen Saver Time\":\"螢幕保護時間\",\"屏保时间\":\"螢幕保護時間\",\"螢幕保護時間\":\"螢幕保護時間\",\"Tiempo del salvapantallas\":\"螢幕保護時間\",\"Search\":\"搜尋\",\"搜索\":\"搜尋\",\"搜尋\":\"搜尋\",\"Buscar\":\"搜尋\",\"Search All\":\"搜尋全部\",\"搜索全部\":\"搜尋全部\",\"搜尋全部\":\"搜尋全部\",\"Buscar todo\":\"搜尋全部\",\"Security\":\"安全性\",\"安全\":\"安全\",\"安全性\":\"安全性\",\"Seguridad\":\"安全性\",\"Select\":\"選擇\",\"Seleccionar\":\"選擇\",\"Select Wi-Fi network\":\"選擇 Wi-Fi 網路\",\"选择 Wi-Fi 网络\":\"選擇 Wi-Fi 網路\",\"選擇 Wi-Fi 網路\":\"選擇 Wi-Fi 網路\",\"Seleccionar red Wi-Fi\":\"選擇 Wi-Fi 網路\",\"Select storage device\":\"選擇儲存裝置\",\"选择存储设备\":\"選擇儲存裝置\",\"選擇儲存裝置\":\"選擇儲存裝置\",\"Seleccionar dispositivo de almacenamiento\":\"選擇儲存裝置\",\"Select your Time Zone\":\"選擇時區\",\"选择时区\":\"選擇時區\",\"選擇時區\":\"選擇時區\",\"Selecciona tu zona horaria\":\"選擇時區\",\"Services\":\"服務\",\"服务\":\"服務\",\"服務\":\"服務\",\"Servicios\":\"服務\",\"Set Time Zone Manually\":\"手動設定時區\",\"手动设置时区\":\"手動設定時區\",\"手動設定時區\":\"手動設定時區\",\"Ajustar zona horaria manualmente\":\"手動設定時區\",\"Smart Scratch\":\"智慧刷碟\",\"智能搓碟\":\"智慧刷碟\",\"智慧刷碟\":\"智慧刷碟\",\"Smart Sync\":\"智慧同步\",\"智能同步\":\"智慧同步\",\"智慧同步\":\"智慧同步\",\"Source\":\"來源\",\"来源\":\"來源\",\"來源\":\"來源\",\"Fuente\":\"來源\",\"Standard\":\"標準\",\"标准\":\"標準\",\"標準\":\"標準\",\"Estándar\":\"標準\",\"Start\":\"開始\",\"开始\":\"開始\",\"開始\":\"開始\",\"Iniciar\":\"開始\",\"Statistics\":\"統計\",\"统计\":\"統計\",\"統計\":\"統計\",\"Estadísticas\":\"統計\",\"Status\":\"狀態\",\"状态\":\"狀態\",\"狀態\":\"狀態\",\"Estado\":\"狀態\",\"Streaming\":\"串流\",\"流媒体\":\"串流\",\"串流\":\"串流\",\"Sync\":\"同步\",\"同步\":\"同步\",\"Sync Button Action\":\"Sync 按鈕動作\",\"Sync 按钮动作\":\"Sync 按鈕動作\",\"Sync 按鈕動作\":\"Sync 按鈕動作\",\"Acción del botón Sync\":\"Sync 按鈕動作\",\"Sync Indicator\":\"同步指示\",\"同步指示\":\"同步指示\",\"Indicador de sincronización\":\"同步指示\",\"Sync Mode\":\"同步模式\",\"同步模式\":\"同步模式\",\"Modo de sincronización\":\"同步模式\",\"Sync Time\":\"同步時間\",\"同步时间\":\"同步時間\",\"同步時間\":\"同步時間\",\"Sincronizar hora\":\"同步時間\",\"System Date\":\"系統日期\",\"系统日期\":\"系統日期\",\"系統日期\":\"系統日期\",\"Fecha del sistema\":\"系統日期\",\"Time Format\":\"時間格式\",\"时间格式\":\"時間格式\",\"時間格式\":\"時間格式\",\"Formato de hora\":\"時間格式\",\"Time Zone\":\"時區\",\"时区\":\"時區\",\"時區\":\"時區\",\"Zona horaria\":\"時區\",\"Time/Date\":\"時間/日期\",\"时间/日期\":\"時間/日期\",\"時間/日期\":\"時間/日期\",\"Hora/Fecha\":\"時間/日期\",\"Touch deck to load playlist\":\"觸控碟機以載入歌單\",\"触摸碟机以加载歌单\":\"觸控碟機以載入歌單\",\"觸控碟機以載入歌單\":\"觸控碟機以載入歌單\",\"Toca el deck para cargar la lista de reproducción\":\"觸控碟機以載入歌單\",\"Track Download Failed\":\"曲目下載失敗\",\"曲目下载失败\":\"曲目下載失敗\",\"曲目下載失敗\":\"曲目下載失敗\",\"Error al descargar la pista\":\"曲目下載失敗\",\"Track End Warning\":\"曲目結束提醒\",\"曲目结束提醒\":\"曲目結束提醒\",\"曲目結束提醒\":\"曲目結束提醒\",\"Aviso de fin de pista\":\"曲目結束提醒\",\"Track Not Available\":\"曲目無法使用\",\"曲目不可用\":\"曲目無法使用\",\"曲目無法使用\":\"曲目無法使用\",\"Pista no disponible\":\"曲目無法使用\",\"Track Preview\":\"曲目預覽\",\"曲目预览\":\"曲目預覽\",\"曲目預覽\":\"曲目預覽\",\"Preescucha de pista\":\"曲目預覽\",\"Track Speed\":\"曲目速度\",\"曲目速度\":\"曲目速度\",\"Velocidad de pista\":\"曲目速度\",\"Track Start Position\":\"曲目起始位置\",\"曲目起始位置\":\"曲目起始位置\",\"Posición de inicio de pista\":\"曲目起始位置\",\"Track Title\":\"曲目標題\",\"曲目标题\":\"曲目標題\",\"曲目標題\":\"曲目標題\",\"Título de pista\":\"曲目標題\",\"Tracklist Waveform\":\"曲目列表波形\",\"曲目列表波形\":\"曲目列表波形\",\"Forma de onda en lista de pistas\":\"曲目列表波形\",\"Tracks\":\"曲目\",\"曲目\":\"曲目\",\"Pistas\":\"曲目\",\"Treble\":\"高音\",\"高音\":\"高音\",\"Agudos\":\"高音\",\"UI Scale\":\"介面縮放\",\"界面缩放\":\"介面縮放\",\"介面縮放\":\"介面縮放\",\"Escala de interfaz\":\"介面縮放\",\"Turntable Mode\":\"唱盤模式\",\"唱盘模式\":\"唱盤模式\",\"唱盤模式\":\"唱盤模式\",\"Modo tocadiscos\":\"唱盤模式\",\"Update\":\"更新\",\"更新\":\"更新\",\"Actualizar\":\"更新\",\"Update FW\":\"更新韌體\",\"更新固件\":\"更新韌體\",\"更新韌體\":\"更新韌體\",\"Actualizar firmware\":\"更新韌體\",\"Update Firmware\":\"更新韌體\",\"Update Now\":\"立即更新\",\"立即更新\":\"立即更新\",\"Actualizar ahora\":\"立即更新\",\"Now\":\"立即\",\"立即\":\"立即\",\"Ahora\":\"立即\",\"Username\":\"使用者名稱\",\"用户名\":\"使用者名稱\",\"使用者名稱\":\"使用者名稱\",\"Nombre de usuario\":\"使用者名稱\",\"VU Meter Mode\":\"VU 表模式\",\"VU 表模式\":\"VU 表模式\",\"Modo vúmetro\":\"VU 表模式\",\"Waveform Orientation\":\"波形方向\",\"波形方向\":\"波形方向\",\"Orientación de forma de onda\":\"波形方向\",\"Waveform Style\":\"波形樣式\",\"波形样式\":\"波形樣式\",\"波形樣式\":\"波形樣式\",\"Estilo de forma de onda\":\"波形樣式\",\"Waveforms\":\"波形\",\"波形\":\"波形\",\"Formas de onda\":\"波形\",\"Wi-Fi Login Error\":\"Wi-Fi 登入錯誤\",\"Wi-Fi 登录错误\":\"Wi-Fi 登入錯誤\",\"Wi-Fi 登入錯誤\":\"Wi-Fi 登入錯誤\",\"Error de inicio de sesión Wi-Fi\":\"Wi-Fi 登入錯誤\",\"You're running the latest version\":\"已是最新版本\",\"已是最新版本\":\"已是最新版本\",\"Tienes la versión más reciente\":\"已是最新版本\",\"Language\":\"語言\",\"语言\":\"語言\",\"語言\":\"語言\",\"Idioma\":\"語言\",\"My Playlists\":\"我的歌單\",\"我的歌单\":\"我的歌單\",\"我的歌單\":\"我的歌單\",\"Mis listas de reproducción\":\"我的歌單\",\"My Collection\":\"我的收藏\",\"我的收藏\":\"我的收藏\",\"Mi colección\":\"我的收藏\",\"On\":\"開\",\"开\":\"開\",\"開\":\"開\",\"Activado\":\"開\",\"Off\":\"關\",\"关\":\"關\",\"關\":\"關\",\"Desactivado\":\"關\",\"Yes\":\"是\",\"是\":\"是\",\"Sí\":\"是\",\"No\":\"否\",\"否\":\"否\",\"Light\":\"淺色\",\"浅色\":\"淺色\",\"淺色\":\"淺色\",\"Claro\":\"淺色\",\"Dark\":\"深色\",\"深色\":\"深色\",\"Oscuro\":\"深色\",\"Control Center\":\"控制中心\",\"控制中心\":\"控制中心\",\"Centro de control\":\"控制中心\",\"Layout\":\"版面\",\"布局\":\"版面\",\"版面\":\"版面\",\"Disposición\":\"版面\",\"Profile\":\"設定檔\",\"配置\":\"設定檔\",\"設定檔\":\"設定檔\",\"Perfil\":\"設定檔\",\"Settings\":\"設定\",\"设置\":\"設定\",\"設定\":\"設定\",\"Ajustes\":\"設定\",\"Display\":\"顯示\",\"显示\":\"顯示\",\"顯示\":\"顯示\",\"Pantalla\":\"顯示\",\"Library\":\"曲庫\",\"Biblioteca\":\"曲庫\",\"Playback\":\"播放\",\"播放\":\"播放\",\"Reproducción\":\"播放\",\"Safety\":\"安全\",\"Protección\":\"安全\",\"Performance\":\"演奏\",\"演奏\":\"演奏\",\"Actuación\":\"演奏\",\"Cues/Loops\":\"Cue / Loop\",\"Cue / Loop\":\"Cue / Loop\",\"Cues / Loops\":\"Cue / Loop\",\"Deck Colors\":\"碟機顏色\",\"碟机颜色\":\"碟機顏色\",\"碟機顏色\":\"碟機顏色\",\"Colores de deck\":\"碟機顏色\",\"Theme\":\"主題\",\"主题\":\"主題\",\"主題\":\"主題\",\"Tema\":\"主題\",\"Advanced\":\"進階\",\"高级\":\"進階\",\"進階\":\"進階\",\"Avanzado\":\"進階\",\"Fx\":\"效果\",\"效果\":\"效果\",\"FX\":\"效果\",\"Couldn't load the login code. Tap the code to retry.\":\"沒能取得登入 QR Code，點一下 QR Code 重試。\",\"没能获取登录二维码，点一下二维码重试。\":\"沒能取得登入 QR Code，點一下 QR Code 重試。\",\"沒能取得登入 QR Code，點一下 QR Code 重試。\":\"沒能取得登入 QR Code，點一下 QR Code 重試。\",\"No se pudo cargar el código de inicio de sesión. Toca el código para reintentar.\":\"沒能取得登入 QR Code，點一下 QR Code 重試。\",\"Confirm on your phone\":\"請在手機上確認\",\"请在手机上确认\":\"請在手機上確認\",\"請在手機上確認\":\"請在手機上確認\",\"Confirma en tu teléfono\":\"請在手機上確認\",\"Scan in the NetEase Cloud Music app, not with the camera or WeChat\":\"用網易雲音樂 App 的「掃一掃」掃碼，不要用相機或微信\",\"用网易云音乐 App 的「扫一扫」扫码，不要用相机或微信\":\"用網易雲音樂 App 的「掃一掃」掃碼，不要用相機或微信\",\"用網易雲音樂 App 的「掃一掃」掃碼，不要用相機或微信\":\"用網易雲音樂 App 的「掃一掃」掃碼，不要用相機或微信\",\"Escanea desde la app de NetEase Cloud Music, no con la cámara o WeChat\":\"用網易雲音樂 App 的「掃一掃」掃碼，不要用相機或微信\",\"Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.\":\"只有一部手機？先用相機拍下這個 QR 碼，再在 App 的「掃一掃」裡點「相簿」選這張照片。\",\"只有一部手机？先用相机拍下这个二维码，再在 App 的「扫一扫」里点「相册」选这张照片。\":\"只有一部手機？先用相機拍下這個 QR 碼，再在 App 的「掃一掃」裡點「相簿」選這張照片。\",\"只有一部手機？先用相機拍下這個 QR 碼，再在 App 的「掃一掃」裡點「相簿」選這張照片。\":\"只有一部手機？先用相機拍下這個 QR 碼，再在 App 的「掃一掃」裡點「相簿」選這張照片。\",\"¿Solo un teléfono? Toma una foto a este código, luego en la app toca Escanear y elige la foto del Álbum.\":\"只有一部手機？先用相機拍下這個 QR 碼，再在 App 的「掃一掃」裡點「相簿」選這張照片。\",\"Scan with your phone camera. Phone and deck must be on the same network.\":\"請用手機相機掃碼。手機和碟機要連同一個 Wi-Fi。\",\"请用手机相机扫码。手机和碟机要连同一个 Wi-Fi。\":\"請用手機相機掃碼。手機和碟機要連同一個 Wi-Fi。\",\"請用手機相機掃碼。手機和碟機要連同一個 Wi-Fi。\":\"請用手機相機掃碼。手機和碟機要連同一個 Wi-Fi。\",\"Escanea con la cámara de tu teléfono. El teléfono y el deck deben estar en la misma red.\":\"請用手機相機掃碼。手機和碟機要連同一個 Wi-Fi。\",\"Not now\":\"暫不登入\",\"暂不登录\":\"暫不登入\",\"暫不登入\":\"暫不登入\",\"Ahora no\":\"暫不登入\",\"Switch account\":\"切換帳號\",\"切换账号\":\"切換帳號\",\"切換帳號\":\"切換帳號\",\"Cambiar de cuenta\":\"切換帳號\",\"Scan to log in\":\"掃碼登入\",\"扫码登录\":\"掃碼登入\",\"掃碼登入\":\"掃碼登入\",\"Entrar con QR\":\"掃碼登入\",\"Connecting to\":\"正在連接\",\"正在连接\":\"正在連接\",\"正在連接\":\"正在連接\",\"Conectando a\":\"正在連接\",\"Waiting for confirmation\":\"等待確認\",\"等待确认\":\"等待確認\",\"等待確認\":\"等待確認\",\"Esperando confirmación\":\"等待確認\",\"WAITING FOR\":\"正在等待\",\"正在等待\":\"正在等待\",\"ESPERANDO A\":\"正在等待\",\"NetEase Cloud Music\":\"網易雲音樂\",\"网易云音乐\":\"網易雲音樂\",\"網易雲音樂\":\"網易雲音樂\",\"Streaming Quality\":\"串流音質\",\"流媒体音质\":\"串流音質\",\"串流音質\":\"串流音質\",\"Calidad de streaming\":\"串流音質\",\"NetEase Download\":\"網易雲下載方式\",\"网易云下载方式\":\"網易雲下載方式\",\"網易雲下載方式\":\"網易雲下載方式\",\"Descarga de NetEase\":\"網易雲下載方式\",\"Official\":\"官方直下\",\"官方直下\":\"官方直下\",\"Oficial\":\"官方直下\",\"Deemix First\":\"Deemix 優先\",\"Deemix 优先\":\"Deemix 優先\",\"Deemix 優先\":\"Deemix 優先\",\"Deemix primero\":\"Deemix 優先\",\"Scan with your phone camera.\":\"用手機相機掃碼\",\"用手机相机扫码\":\"用手機相機掃碼\",\"用手機相機掃碼\":\"用手機相機掃碼\",\"Escanea con la cámara de tu teléfono.\":\"用手機相機掃碼\",\"Low\":\"低\",\"低\":\"低\",\"Baja\":\"低\",\"High\":\"高\",\"高\":\"高\",\"Alta\":\"高\",\"Max\":\"最高\",\"最高\":\"最高\",\"Máxima\":\"最高\",\"OmniSource (Drives in Streaming)\":\"OmniSource（在串流中顯示 USB/SD）\",\"OmniSource（在流媒体中显示 U 盘/SD）\":\"OmniSource（在串流中顯示 USB/SD）\",\"OmniSource（在串流中顯示 USB/SD）\":\"OmniSource（在串流中顯示 USB/SD）\",\"OmniSource (unidades en streaming)\":\"OmniSource（在串流中顯示 USB/SD）\",\"Master Soft Clipper\":\"0dB 防破音軟限幅\",\"0dB 防破音软限幅\":\"0dB 防破音軟限幅\",\"0dB 防破音軟限幅\":\"0dB 防破音軟限幅\",\"Soft Clipper master\":\"0dB 防破音軟限幅\",\"Auto-Gain\":\"自動增益\",\"自动增益\":\"自動增益\",\"自動增益\":\"自動增益\",\"Ganancia automática\":\"自動增益\",\"Hi-Fi Output\":\"Hi-Fi 高頻補償輸出\",\"Hi-Fi 高频补偿输出\":\"Hi-Fi 高頻補償輸出\",\"Hi-Fi 高頻補償輸出\":\"Hi-Fi 高頻補償輸出\",\"Salida Hi-Fi\":\"Hi-Fi 高頻補償輸出\",\"Pro DJ Link\":\"Pro DJ Link\",\"Remote Load (LAN API)\":\"遠端載入（區域網路 API）\",\"远程加载（局域网 API）\":\"遠端載入（區域網路 API）\",\"遠端載入（區域網路 API）\":\"遠端載入（區域網路 API）\",\"Carga remota (API LAN)\":\"遠端載入（區域網路 API）\",\"Lossless\":\"無損\",\"无损\":\"無損\",\"無損\":\"無損\",\"Sin pérdidas\":\"無損\",\"Stems\":\"分軌 Stems\",\"分轨 Stems\":\"分軌 Stems\",\"分軌 Stems\":\"分軌 Stems\",\"Checking GitHub…\":\"正在檢查 GitHub…\",\"正在检查 GitHub…\":\"正在檢查 GitHub…\",\"正在檢查 GitHub…\":\"正在檢查 GitHub…\",\"Comprobando GitHub…\":\"正在檢查 GitHub…\",\"Updating…\":\"正在更新…\",\"正在更新…\":\"正在更新…\",\"Actualizando…\":\"正在更新…\",\"GitHub unreachable\":\"無法連線 GitHub\",\"无法连接 GitHub\":\"無法連線 GitHub\",\"無法連線 GitHub\":\"無法連線 GitHub\",\"No se puede conectar con GitHub\":\"無法連線 GitHub\",\"New release available:\":\"有新版本：\",\"有新版本：\":\"有新版本：\",\"Nueva versión disponible:\":\"有新版本：\",\"Up to date\":\"已是最新\",\"已是最新\":\"已是最新\",\"Actualizado\":\"已是最新\",\"no release found (no releases yet, or the repository is private)\":\"未找到發佈版本（倉庫尚無發佈，或為私有倉庫）\",\"未找到发布版本（仓库还没有发布，或是私有仓库）\":\"未找到發佈版本（倉庫尚無發佈，或為私有倉庫）\",\"未找到發佈版本（倉庫尚無發佈，或為私有倉庫）\":\"未找到發佈版本（倉庫尚無發佈，或為私有倉庫）\",\"no se encontró ninguna versión (aún no hay versiones o el repositorio es privado)\":\"未找到發佈版本（倉庫尚無發佈，或為私有倉庫）\",\"Update Failed\":\"更新失敗\",\"更新失败\":\"更新失敗\",\"更新失敗\":\"更新失敗\",\"Error al actualizar\":\"更新失敗\",\"update download failed\":\"更新下載失敗\",\"更新下载失败\":\"更新下載失敗\",\"更新下載失敗\":\"更新下載失敗\",\"error al descargar la actualización\":\"更新下載失敗\",\"update download too large\":\"更新檔案過大\",\"更新文件过大\":\"更新檔案過大\",\"更新檔案過大\":\"更新檔案過大\",\"archivo de actualización demasiado grande\":\"更新檔案過大\",\"update refused: this release is not signed\":\"已拒絕更新：此版本沒有簽章\",\"已拒绝更新：此版本没有签名\":\"已拒絕更新：此版本沒有簽章\",\"已拒絕更新：此版本沒有簽章\":\"已拒絕更新：此版本沒有簽章\",\"actualización rechazada: esta versión no está firmada\":\"已拒絕更新：此版本沒有簽章\",\"update refused: the release signature is not valid\":\"已拒絕更新：版本簽章無效\",\"已拒绝更新：版本签名无效\":\"已拒絕更新：版本簽章無效\",\"已拒絕更新：版本簽章無效\":\"已拒絕更新：版本簽章無效\",\"actualización rechazada: la firma de la versión no es válida\":\"已拒絕更新：版本簽章無效\",\"update refused: this build has no trusted release key\":\"已拒絕更新：此韌體沒有內建可信發佈金鑰\",\"已拒绝更新：此固件没有内置可信发布密钥\":\"已拒絕更新：此韌體沒有內建可信發佈金鑰\",\"已拒絕更新：此韌體沒有內建可信發佈金鑰\":\"已拒絕更新：此韌體沒有內建可信發佈金鑰\",\"actualización rechazada: esta compilación no tiene clave de lanzamiento de confianza\":\"已拒絕更新：此韌體沒有內建可信發佈金鑰\",\"update refused: the file is not in the signed checksum list\":\"已拒絕更新：檔案不在已簽章的校驗清單中\",\"已拒绝更新：文件不在已签名的校验清单中\":\"已拒絕更新：檔案不在已簽章的校驗清單中\",\"已拒絕更新：檔案不在已簽章的校驗清單中\":\"已拒絕更新：檔案不在已簽章的校驗清單中\",\"actualización rechazada: el archivo no está en la lista de sumas de verificación firmada\":\"已拒絕更新：檔案不在已簽章的校驗清單中\",\"update refused: the file does not match the signed checksum\":\"已拒絕更新：檔案與已簽章的校驗值不符\",\"已拒绝更新：文件与已签名的校验值不符\":\"已拒絕更新：檔案與已簽章的校驗值不符\",\"已拒絕更新：檔案與已簽章的校驗值不符\":\"已拒絕更新：檔案與已簽章的校驗值不符\",\"actualización rechazada: el archivo no coincide con la suma de verificación firmada\":\"已拒絕更新：檔案與已簽章的校驗值不符\",\"update refused: this release is not newer than the installed one\":\"已拒絕更新：此版本不比已安裝的版本新\",\"已拒绝更新：此版本不比已安装的版本新\":\"已拒絕更新：此版本不比已安裝的版本新\",\"已拒絕更新：此版本不比已安裝的版本新\":\"已拒絕更新：此版本不比已安裝的版本新\",\"actualización rechazada: esta versión no es más reciente que la instalada\":\"已拒絕更新：此版本不比已安裝的版本新\",\"update refused: the signature is for a different release\":\"已拒絕更新：簽章屬於另一個發佈版本\",\"已拒绝更新：签名属于另一个发布版本\":\"已拒絕更新：簽章屬於另一個發佈版本\",\"已拒絕更新：簽章屬於另一個發佈版本\":\"已拒絕更新：簽章屬於另一個發佈版本\",\"actualización rechazada: la firma corresponde a otra versión\":\"已拒絕更新：簽章屬於另一個發佈版本\",\"update refused: not enough free space on the deck\":\"已拒絕更新：碟機剩餘空間不足\",\"已拒绝更新：碟机剩余空间不足\":\"已拒絕更新：碟機剩餘空間不足\",\"已拒絕更新：碟機剩餘空間不足\":\"已拒絕更新：碟機剩餘空間不足\",\"actualización rechazada: no hay suficiente espacio libre en el deck\":\"已拒絕更新：碟機剩餘空間不足\",\"Send Anonymous Usage Statistics\":\"傳送匿名使用統計\",\"发送匿名使用统计\":\"傳送匿名使用統計\",\"傳送匿名使用統計\":\"傳送匿名使用統計\",\"Enviar estadísticas de uso anónimas\":\"傳送匿名使用統計\",\"Debug Information\":\"除錯資訊\",\"调试信息\":\"除錯資訊\",\"除錯資訊\":\"除錯資訊\",\"Información de depuración\":\"除錯資訊\",\"Save to Source\":\"儲存到來源\",\"保存到来源\":\"儲存到來源\",\"儲存到來源\":\"儲存到來源\",\"Guardar en fuente\":\"儲存到來源\",\"Other Available Updates\":\"其他可用更新\",\"其他可用更新\":\"其他可用更新\",\"Otras actualizaciones disponibles\":\"其他可用更新\",\"No updates available\":\"沒有可用更新\",\"没有可用更新\":\"沒有可用更新\",\"沒有可用更新\":\"沒有可用更新\",\"No hay actualizaciones disponibles\":\"沒有可用更新\",\"Screen Brightness\":\"螢幕亮度\",\"屏幕亮度\":\"螢幕亮度\",\"螢幕亮度\":\"螢幕亮度\",\"Brillo de pantalla\":\"螢幕亮度\",\"Screen (Plugged In)\":\"螢幕（接上電源）\",\"屏幕（接通电源）\":\"螢幕（接上電源）\",\"螢幕（接上電源）\":\"螢幕（接上電源）\",\"Pantalla (Conectado a la corriente)\":\"螢幕（接上電源）\",\"Screen (Battery)\":\"螢幕（電池）\",\"屏幕（电池）\":\"螢幕（電池）\",\"螢幕（電池）\":\"螢幕（電池）\",\"Pantalla (Batería)\":\"螢幕（電池）\",\"Checking...\":\"正在檢查…\",\"正在检查…\":\"正在檢查…\",\"正在檢查…\":\"正在檢查…\",\"Comprobando…\":\"正在檢查…\",\"Options\":\"選項\",\"选项\":\"選項\",\"選項\":\"選項\",\"Opciones\":\"選項\",\"This will wipe all user settings and passwords from this device and restore it to its factory default configuration. The device will reboot during this process.\":\"這將清除本裝置上的所有使用者設定與密碼，並恢復原廠預設設定。裝置會在此過程中重新啟動。\",\"这将清除本设备上的所有用户设置和密码，并恢复出厂默认配置。设备会在此过程中重启。\":\"這將清除本裝置上的所有使用者設定與密碼，並恢復原廠預設設定。裝置會在此過程中重新啟動。\",\"這將清除本裝置上的所有使用者設定與密碼，並恢復原廠預設設定。裝置會在此過程中重新啟動。\":\"這將清除本裝置上的所有使用者設定與密碼，並恢復原廠預設設定。裝置會在此過程中重新啟動。\",\"Esto borrará todos los ajustes de usuario y contraseñas de este dispositivo y lo restaurará a su configuración predeterminada de fábrica. El dispositivo se reiniciará durante este proceso.\":\"這將清除本裝置上的所有使用者設定與密碼，並恢復原廠預設設定。裝置會在此過程中重新啟動。\",\"Version: ${version}\":\"版本：${version}\",\"版本：${version}\":\"版本：${version}\",\"Versión: ${version}\":\"版本：${version}\",\"Prepare\":\"準備\",\"准备\":\"準備\",\"準備\":\"準備\",\"Preparar\":\"準備\",\"The QR code expired.\":\"QR Code 已過期。\",\"二维码已过期。\":\"QR Code 已過期。\",\"QR Code 已過期。\":\"QR Code 已過期。\",\"El código QR ha caducado.\":\"QR Code 已過期。\",\"Tap for a new QR code\":\"點這裡換一個新 QR Code\",\"点这里换一个新二维码\":\"點這裡換一個新 QR Code\",\"點這裡換一個新 QR Code\":\"點這裡換一個新 QR Code\",\"Toca para obtener un nuevo código QR\":\"點這裡換一個新 QR Code\",\"4-Deck Role\":\"四軌角色\",\"四轨角色\":\"四軌角色\",\"四軌角色\":\"四軌角色\",\"Rol de 4 decks\":\"四軌角色\",\"Auto\":\"自動\",\"自动\":\"自動\",\"自動\":\"自動\",\"Automático\":\"自動\",\"Turn Off\":\"關機\",\"关机\":\"關機\",\"關機\":\"關機\",\"Apagar\":\"關機\",\"Power\":\"電源\",\"电源\":\"電源\",\"電源\":\"電源\",\"Energía\":\"電源\",\"Censor Button Behavior\":\"Censor 鍵行為\",\"Censor 键行为\":\"Censor 鍵行為\",\"Censor 鍵行為\":\"Censor 鍵行為\",\"Comportamiento del botón Censor\":\"Censor 鍵行為\",\"Silent Cue\":\"靜音 Cue\",\"静音 Cue\":\"靜音 Cue\",\"靜音 Cue\":\"靜音 Cue\",\"Waveform Zoom\":\"波形縮放\",\"波形缩放\":\"波形縮放\",\"波形縮放\":\"波形縮放\",\"Zoom de onda\":\"波形縮放\",\"Open Library\":\"開啟曲庫\",\"打开曲库\":\"開啟曲庫\",\"開啟曲庫\":\"開啟曲庫\",\"Abrir biblioteca\":\"開啟曲庫\",\"Master Limiter\":\"原廠主輸出限幅 (dB)\",\"原厂主输出限幅 (dB)\":\"原廠主輸出限幅 (dB)\",\"原廠主輸出限幅 (dB)\":\"原廠主輸出限幅 (dB)\",\"Limitador master\":\"原廠主輸出限幅 (dB)\",\"Web Console\":\"網頁控制台\",\"网页控制台\":\"網頁控制台\",\"網頁控制台\":\"網頁控制台\",\"Consola web\":\"網頁控制台\",\"Access Code\":\"存取碼\",\"访问码\":\"存取碼\",\"存取碼\":\"存取碼\",\"Código de acceso\":\"存取碼\",\"Trigger Source\":\"觸發來源\",\"触发来源\":\"觸發來源\",\"觸發來源\":\"觸發來源\",\"Fuente de disparo\":\"觸發來源\",\"Fader Echo\":\"推桿回音\",\"推子回音\":\"推桿回音\",\"推桿回音\":\"推桿回音\",\"Fader Echo: Up\":\"推桿回音：僅豎推\",\"推子回音：仅竖推\":\"推桿回音：僅豎推\",\"推桿回音：僅豎推\":\"推桿回音：僅豎推\",\"Fader Echo: subir\":\"推桿回音：僅豎推\",\"Fader Echo: All\":\"推桿回音：全部\",\"推子回音：全部\":\"推桿回音：全部\",\"推桿回音：全部\":\"推桿回音：全部\",\"Fader Echo: todos\":\"推桿回音：全部\",\"All Faders\":\"全部推桿\",\"全部推子\":\"全部推桿\",\"全部推桿\":\"全部推桿\",\"Todos\":\"全部\",\"Upfader Only\":\"僅豎推\",\"仅竖推\":\"僅豎推\",\"僅豎推\":\"僅豎推\",\"Solo upfader\":\"僅豎推\",\"Upfader\":\"豎推\",\"竖推\":\"豎推\",\"豎推\":\"豎推\",\"All\":\"全部\",\"全部\":\"全部\",\"Pad LED Brightness\":\"打擊墊亮度\",\"打击垫亮度\":\"打擊墊亮度\",\"打擊墊亮度\":\"打擊墊亮度\",\"Brillo LED de pads\":\"打擊墊亮度\",\"Dual-Column Browser\":\"雙欄瀏覽\",\"双栏浏览\":\"雙欄瀏覽\",\"雙欄瀏覽\":\"雙欄瀏覽\",\"Navegador de dos columnas\":\"雙欄瀏覽\",\"Beat Jump Pad Bank\":\"節拍跳躍打擊墊\",\"节拍跳跃打击垫\":\"節拍跳躍打擊墊\",\"節拍跳躍打擊墊\":\"節拍跳躍打擊墊\",\"Banco de pads Beat Jump\":\"節拍跳躍打擊墊\",\"Swap Loop / Beat Jump\":\"互換循環 / 節拍跳躍\",\"互换循环 / 节拍跳跃\":\"互換循環 / 節拍跳躍\",\"互換循環 / 節拍跳躍\":\"互換循環 / 節拍跳躍\",\"Intercambiar Loop / Beat Jump\":\"互換循環 / 節拍跳躍\",\"Reverse Jog Wheel\":\"反轉轉盤方向\",\"反转转盘方向\":\"反轉轉盤方向\",\"反轉轉盤方向\":\"反轉轉盤方向\",\"Invertir rueda jog\":\"反轉轉盤方向\",\"Reverse Left Jog Wheel\":\"反轉左側轉盤方向\",\"反转左侧转盘方向\":\"反轉左側轉盤方向\",\"反轉左側轉盤方向\":\"反轉左側轉盤方向\",\"Invertir rueda jog izquierda\":\"反轉左側轉盤方向\",\"Reverse Right Jog Wheel\":\"反轉右側轉盤方向\",\"反转右侧转盘方向\":\"反轉右側轉盤方向\",\"反轉右側轉盤方向\":\"反轉右側轉盤方向\",\"Invertir rueda jog derecha\":\"反轉右側轉盤方向\",\"Sync Guard Tolerance\":\"同步保護容差\",\"同步保护容差\":\"同步保護容差\",\"同步保護容差\":\"同步保護容差\",\"Tolerancia de Sync Guard\":\"同步保護容差\",\"Restore BPM on Sync Off\":\"關閉 Sync 時還原原 BPM\",\"关闭 Sync 时恢复原 BPM\":\"關閉 Sync 時還原原 BPM\",\"關閉 Sync 時還原原 BPM\":\"關閉 Sync 時還原原 BPM\",\"Restaurar BPM al apagar Sync\":\"關閉 Sync 時還原原 BPM\",\"Stems EQ\":\"分軌 EQ\",\"分轨 EQ\":\"分軌 EQ\",\"分軌 EQ\":\"分軌 EQ\",\"Stems EQ Mode\":\"分軌 EQ 模式\",\"分轨 EQ 模式\":\"分軌 EQ 模式\",\"分軌 EQ 模式\":\"分軌 EQ 模式\",\"Modo Stems EQ\":\"分軌 EQ 模式\",\"Color FX Style\":\"先鋒風格效果 (Color FX)\",\"先锋风格效果 (Color FX)\":\"先鋒風格效果 (Color FX)\",\"先鋒風格效果 (Color FX)\":\"先鋒風格效果 (Color FX)\",\"Estilo Color FX\":\"先鋒風格效果 (Color FX)\",\"Spiral\":\"Spiral\",\"Pitch Echo\":\"Pitch Echo\",\"Slip Roll\":\"Slip Roll\",\"Dub Echo\":\"Dub Echo\",\"Space\":\"Space\",\"ENGINEX VIEW PRESET\":\"ENGINEX 視圖預設\",\"ENGINEX 视图预设\":\"ENGINEX 視圖預設\",\"ENGINEX 視圖預設\":\"ENGINEX 視圖預設\",\"PREAJUSTE DE VISTA ENGINEX\":\"ENGINEX 視圖預設\",\"Stems LAN renderer online:\":\"區域網路分軌主機在線：\",\"局域网分轨主机在线：\":\"區域網路分軌主機在線：\",\"區域網路分軌主機在線：\":\"區域網路分軌主機在線：\",\"Renderizador LAN de Stems en línea:\":\"區域網路分軌主機在線：\",\"Stems LAN renderer offline:\":\"區域網路分軌主機離線：\",\"局域网分轨主机离线：\":\"區域網路分軌主機離線：\",\"區域網路分軌主機離線：\":\"區域網路分軌主機離線：\",\"Renderizador LAN de Stems desconectado:\":\"區域網路分軌主機離線：\",\"On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.\":\"本機分軌（基礎音質）。如需高音質分軌，請在同一區域網路的電腦上執行 EngineX Stems 服務。\",\"本机分轨（基础音质）。如需高音质分轨，请在同一局域网的电脑上运行 EngineX Stems 服务。\":\"本機分軌（基礎音質）。如需高音質分軌，請在同一區域網路的電腦上執行 EngineX Stems 服務。\",\"本機分軌（基礎音質）。如需高音質分軌，請在同一區域網路的電腦上執行 EngineX Stems 服務。\":\"本機分軌（基礎音質）。如需高音質分軌，請在同一區域網路的電腦上執行 EngineX Stems 服務。\",\"Stems en el deck (calidad básica). Para mayor calidad, ejecuta EngineX Stems en un ordenador de la misma red.\":\"本機分軌（基礎音質）。如需高音質分軌，請在同一區域網路的電腦上執行 EngineX Stems 服務。\",\"High-quality stems:\":\"高音質分軌：\",\"高音质分轨：\":\"高音質分軌：\",\"高音質分軌：\":\"高音質分軌：\",\"Stems de alta calidad:\":\"高音質分軌：\",\"On-deck stems (basic quality): %1 only offers hpss, which is not used.\":\"本機分軌（基礎音質）：%1 只提供 hpss，不會使用。\",\"本机分轨（基础音质）：%1 只提供 hpss，不会使用。\":\"本機分軌（基礎音質）：%1 只提供 hpss，不會使用。\",\"本機分軌（基礎音質）：%1 只提供 hpss，不會使用。\":\"本機分軌（基礎音質）：%1 只提供 hpss，不會使用。\",\"Stems en el deck (calidad básica): %1 solo ofrece hpss, que no se utiliza.\":\"本機分軌（基礎音質）：%1 只提供 hpss，不會使用。\",\"For high-quality stems, that computer needs the htdemucs model.\":\"如需高音質分軌，該電腦需要安裝 htdemucs 模型。\",\"如需高音质分轨，该电脑需要安装 htdemucs 模型。\":\"如需高音質分軌，該電腦需要安裝 htdemucs 模型。\",\"如需高音質分軌，該電腦需要安裝 htdemucs 模型。\":\"如需高音質分軌，該電腦需要安裝 htdemucs 模型。\",\"Para stems de alta calidad, ese ordenador necesita el modelo htdemucs.\":\"如需高音質分軌，該電腦需要安裝 htdemucs 模型。\",\"~%1 min\":\"約 %1 分鐘\",\"约 %1 分钟\":\"約 %1 分鐘\",\"約 %1 分鐘\":\"約 %1 分鐘\",\"<1 min\":\"不到 1 分鐘\",\"不到 1 分钟\":\"不到 1 分鐘\",\"不到 1 分鐘\":\"不到 1 分鐘\",\"Both decks are playing. Free one deck, then tap Stems again\":\"兩台都在播放，空出一台再點 Stems\",\"两台都在播放，空出一台再点 Stems\":\"兩台都在播放，空出一台再點 Stems\",\"兩台都在播放，空出一台再點 Stems\":\"兩台都在播放，空出一台再點 Stems\",\"Los dos decks están sonando. Libera uno y vuelve a pulsar Stems\":\"兩台都在播放，空出一台再點 Stems\",\"All decks are playing. Free one deck, then tap Stems again\":\"所有碟機都在播放，空出一台再點 Stems\",\"所有碟机都在播放，空出一台再点 Stems\":\"所有碟機都在播放，空出一台再點 Stems\",\"所有碟機都在播放，空出一台再點 Stems\":\"所有碟機都在播放，空出一台再點 Stems\",\"Todos los decks están sonando. Libera uno y vuelve a pulsar Stems\":\"所有碟機都在播放，空出一台再點 Stems\",\"Download failed\":\"下載失敗\",\"下载失败\":\"下載失敗\",\"下載失敗\":\"下載失敗\",\"Descarga fallida\":\"下載失敗\",\"Stem\":\"分軌 Stems\",\"Separar\":\"分軌 Stems\",\"Cue Countdown\":\"熱標拍數倒數\",\"热标拍数倒数\":\"熱標拍數倒數\",\"熱標拍數倒數\":\"熱標拍數倒數\",\"Cuenta atrás de Cue\":\"熱標拍數倒數\",\"Mixer Menu\":\"混音器選單\",\"混音台菜单\":\"混音器選單\",\"混音器選單\":\"混音器選單\",\"Menú del mezclador\":\"混音器選單\",\"Mixer Settings\":\"混音器設定\",\"混音台设置\":\"混音器設定\",\"混音器設定\":\"混音器設定\",\"Ajustes del mezclador\":\"混音器設定\",\"Channels\":\"通道\",\"通道\":\"通道\",\"Canales\":\"通道\",\"Input\":\"輸入\",\"输入\":\"輸入\",\"輸入\":\"輸入\",\"Entrada\":\"輸入\",\"Player\":\"碟機\",\"Reproductor\":\"碟機\",\"Line In\":\"線路輸入\",\"线路输入\":\"線路輸入\",\"線路輸入\":\"線路輸入\",\"Entrada de línea\":\"線路輸入\",\"Engine\":\"Engine\",\"Shadow Deck Mode\":\"影子軌模式\",\"影子轨模式\":\"影子軌模式\",\"影子軌模式\":\"影子軌模式\",\"Modo Shadow Deck\":\"影子軌模式\",\"Auto: copyable tracks load locally like a local deck; uncopyable CDJ tracks show CDJ waveforms\":\"自動：對端曲目可複製時由本機載入（同本機顯示）；無法複製時顯示 CDJ 波形\",\"自动：对端曲目可拷贝时由本机加载（同本机显示）；无法拷贝时显示 CDJ 波形\":\"自動：對端曲目可複製時由本機載入（同本機顯示）；無法複製時顯示 CDJ 波形\",\"自動：對端曲目可複製時由本機載入（同本機顯示）；無法複製時顯示 CDJ 波形\":\"自動：對端曲目可複製時由本機載入（同本機顯示）；無法複製時顯示 CDJ 波形\",\"Auto: las pistas que se pueden copiar se cargan como en un deck local; las de CDJ que no se pueden copiar muestran la forma de onda del CDJ\":\"自動：對端曲目可複製時由本機載入（同本機顯示）；無法複製時顯示 CDJ 波形\",\"All Engine Mode: Engine loads every source and shows it exactly like a local deck\":\"全部 Engine 模式：所有對端曲目均由本機載入，與本機顯示一模一樣\",\"全部 Engine 模式：所有对端曲目均由本机加载，与本机显示一模一样\":\"全部 Engine 模式：所有對端曲目均由本機載入，與本機顯示一模一樣\",\"全部 Engine 模式：所有對端曲目均由本機載入，與本機顯示一模一樣\":\"全部 Engine 模式：所有對端曲目均由本機載入，與本機顯示一模一樣\",\"Modo todo Engine: Engine carga todas las fuentes y las muestra igual que un deck local\":\"全部 Engine 模式：所有對端曲目均由本機載入，與本機顯示一模一樣\",\"All CDJ Mode: no track is loaded for any source (CDJ / Pro DJ Link view)\":\"全部 CDJ 模式：不載入對端音訊，一律顯示 CDJ 式波形\",\"全部 CDJ 模式：不加载对端音频，一律显示 CDJ 式波形\":\"全部 CDJ 模式：不載入對端音訊，一律顯示 CDJ 式波形\",\"全部 CDJ 模式：不載入對端音訊，一律顯示 CDJ 式波形\":\"全部 CDJ 模式：不載入對端音訊，一律顯示 CDJ 式波形\",\"Modo todo CDJ: no se carga ninguna pista de ninguna fuente (vista CDJ / Pro DJ Link)\":\"全部 CDJ 模式：不載入對端音訊，一律顯示 CDJ 式波形\",\"All Engine Mode\":\"全部 Engine 模式\",\"全部 Engine 模式\":\"全部 Engine 模式\",\"Modo todo Engine\":\"全部 Engine 模式\",\"All CDJ Mode\":\"全部 CDJ 模式\",\"全部 CDJ 模式\":\"全部 CDJ 模式\",\"Modo todo CDJ\":\"全部 CDJ 模式\",\"All Engine Mode: no CDJ waveform on Line In\":\"全部 Engine 模式下 Line In 不顯示 CDJ 波形\",\"全部 Engine 模式下 Line In 不显示 CDJ 波形\":\"全部 Engine 模式下 Line In 不顯示 CDJ 波形\",\"全部 Engine 模式下 Line In 不顯示 CDJ 波形\":\"全部 Engine 模式下 Line In 不顯示 CDJ 波形\",\"Modo todo Engine: sin forma de onda de CDJ en la entrada de línea\":\"全部 Engine 模式下 Line In 不顯示 CDJ 波形\",\"Downloading\":\"正在下載\",\"Descargando\":\"正在下載\",\"Loading\":\"正在載入\",\"正在加载\":\"正在載入\",\"正在載入\":\"正在載入\",\"Cargando\":\"正在載入\",\"Waiting for source analysis\":\"等待來源碟機分析波形\",\"等待源碟机分析波形\":\"等待來源碟機分析波形\",\"等待來源碟機分析波形\":\"等待來源碟機分析波形\",\"Esperando el análisis de la fuente\":\"等待來源碟機分析波形\",\"Failed to open file within appropriate time.\":\"未能在規定時間內開啟檔案。\",\"未能在规定时间内打开文件。\":\"未能在規定時間內開啟檔案。\",\"未能在規定時間內開啟檔案。\":\"未能在規定時間內開啟檔案。\",\"No se pudo abrir el archivo a tiempo.\":\"未能在規定時間內開啟檔案。\",\"Could not load via network.\":\"無法透過網路載入。\",\"无法通过网络加载。\":\"無法透過網路載入。\",\"無法透過網路載入。\":\"無法透過網路載入。\",\"No se pudo cargar por la red.\":\"無法透過網路載入。\",\"Retrying…\":\"正在重試…\",\"正在重试…\":\"正在重試…\",\"正在重試…\":\"正在重試…\",\"Reintentando…\":\"正在重試…\",\"Streaming: no file to copy from CDJ.\":\"串流：CDJ 無檔案可複製。\",\"流媒体：CDJ 无文件可拷贝。\":\"串流：CDJ 無檔案可複製。\",\"串流：CDJ 無檔案可複製。\":\"串流：CDJ 無檔案可複製。\",\"Streaming: no hay archivo que copiar del CDJ.\":\"串流：CDJ 無檔案可複製。\",\"rekordbox Link: no file to copy from CDJ.\":\"rekordbox Link：CDJ 無檔案可複製。\",\"rekordbox Link：CDJ 无文件可拷贝。\":\"rekordbox Link：CDJ 無檔案可複製。\",\"rekordbox Link：CDJ 無檔案可複製。\":\"rekordbox Link：CDJ 無檔案可複製。\",\"rekordbox Link: no hay archivo que copiar del CDJ.\":\"rekordbox Link：CDJ 無檔案可複製。\",\"CD or 2nd USB: no file to copy from CDJ.\":\"CD 或第二 USB：CDJ 無檔案可複製。\",\"CD 或第二 USB：CDJ 无文件可拷贝。\":\"CD 或第二 USB：CDJ 無檔案可複製。\",\"CD 或第二 USB：CDJ 無檔案可複製。\":\"CD 或第二 USB：CDJ 無檔案可複製。\",\"CD o 2.º USB: no hay archivo que copiar del CDJ.\":\"CD 或第二 USB：CDJ 無檔案可複製。\",\"Restart Engine to apply? Playback will stop.\":\"需要重新啟動 Engine，播放會中斷。\",\"需要重启 Engine，播放会中断。\":\"需要重新啟動 Engine，播放會中斷。\",\"需要重新啟動 Engine，播放會中斷。\":\"需要重新啟動 Engine，播放會中斷。\",\"¿Reiniciar Engine para aplicarlo? La reproducción se detendrá.\":\"需要重新啟動 Engine，播放會中斷。\",\"PERFORMANCE LAYOUT\":\"演出配置\",\"演出布局\":\"演出配置\",\"演出配置\":\"演出配置\",\"DISPOSICIÓN DE ACTUACIÓN\":\"演出配置\",\"DECK BEHAVIOR\":\"碟機行為\",\"碟机行为\":\"碟機行為\",\"碟機行為\":\"碟機行為\",\"COMPORTAMIENTO DEL DECK\":\"碟機行為\",\"Deck Type\":\"碟機視圖\",\"碟机视图\":\"碟機視圖\",\"碟機視圖\":\"碟機視圖\",\"Tipo de deck\":\"碟機視圖\",\"Deck Layout\":\"碟機排列\",\"碟机排列\":\"碟機排列\",\"碟機排列\":\"碟機排列\",\"Disposición de decks\":\"碟機排列\",\"Performance Library\":\"同屏曲庫\",\"同屏曲库\":\"同屏曲庫\",\"同屏曲庫\":\"同屏曲庫\",\"Biblioteca de actuación\":\"同屏曲庫\",\"Main FX\":\"主效果欄\",\"主效果栏\":\"主效果欄\",\"主效果欄\":\"主效果欄\",\"FX principales\":\"主效果欄\",\"Pitch Bend → Beat Jump\":\"Pitch Bend 按鍵改為 Beat Jump\",\"Pitch Bend 按键改为 Beat Jump\":\"Pitch Bend 按鍵改為 Beat Jump\",\"Pitch Bend 按鍵改為 Beat Jump\":\"Pitch Bend 按鍵改為 Beat Jump\",\"FX Slot 1\":\"FX 槽位 1\",\"FX 槽位 1\":\"FX 槽位 1\",\"Ranura FX 1\":\"FX 槽位 1\",\"FX Slot 2\":\"FX 槽位 2\",\"FX 槽位 2\":\"FX 槽位 2\",\"Ranura FX 2\":\"FX 槽位 2\",\"FX Slot 3\":\"FX 槽位 3\",\"FX 槽位 3\":\"FX 槽位 3\",\"Ranura FX 3\":\"FX 槽位 3\",\"FX Slot 4\":\"FX 槽位 4\",\"FX 槽位 4\":\"FX 槽位 4\",\"Ranura FX 4\":\"FX 槽位 4\",\"Enable for Dual Deck\":\"啟用雙層播放\",\"启用双层播放\":\"啟用雙層播放\",\"啟用雙層播放\":\"啟用雙層播放\",\"Activar para doble deck\":\"啟用雙層播放\",\"Deck Swap\":\"左右層互換\",\"左右层互换\":\"左右層互換\",\"左右層互換\":\"左右層互換\",\"Intercambio de decks\":\"左右層互換\",\"X Fader\":\"交叉推桿\",\"交叉推子\":\"交叉推桿\",\"交叉推桿\":\"交叉推桿\",\"X-Fader\":\"交叉推桿\",\"X Fader Contour\":\"交叉推桿曲線\",\"交叉推子曲线\":\"交叉推桿曲線\",\"交叉推桿曲線\":\"交叉推桿曲線\",\"Curva del crossfader\":\"交叉推桿曲線\",\"Stop Time\":\"停盤時間\",\"停盘时间\":\"停盤時間\",\"停盤時間\":\"停盤時間\",\"Tiempo de parada\":\"停盤時間\",\"FAST\":\"快\",\"快\":\"快\",\"RÁPIDO\":\"快\",\"SLOW\":\"慢\",\"慢\":\"慢\",\"LENTO\":\"慢\",\"Split Cue\":\"分離監聽\",\"分离监听\":\"分離監聽\",\"分離監聽\":\"分離監聽\",\"Cue dividido\":\"分離監聽\",\"Software FX\":\"軟體效果\",\"软件效果\":\"軟體效果\",\"軟體效果\":\"軟體效果\",\"FX de software\":\"軟體效果\",\"Open Recording\":\"開啟錄音\",\"打开录音\":\"開啟錄音\",\"開啟錄音\":\"開啟錄音\",\"Abrir grabación\":\"開啟錄音\",\"Mic\":\"麥克風\",\"麦克风\":\"麥克風\",\"麥克風\":\"麥克風\",\"Mic / Aux\":\"麥克風 / Aux\",\"麦克风 / Aux\":\"麥克風 / Aux\",\"麥克風 / Aux\":\"麥克風 / Aux\",\"Cue/Loop Quantization\":\"Cue/Loop 量化精度\",\"Cue/Loop 量化精度\":\"Cue/Loop 量化精度\",\"Cuantización de Cue/Loop\":\"Cue/Loop 量化精度\",\"Link Beat Jump / Loop Size Controls\":\"連動節拍跳躍與 Loop 長度\",\"联动节拍跳跃与 Loop 长度\":\"連動節拍跳躍與 Loop 長度\",\"連動節拍跳躍與 Loop 長度\":\"連動節拍跳躍與 Loop 長度\",\"Vincular controles de Beat Jump / tamaño de loop\":\"連動節拍跳躍與 Loop 長度\",\"Smart Loops\":\"智慧 Loop\",\"智能 Loop\":\"智慧 Loop\",\"智慧 Loop\":\"智慧 Loop\",\"Loops inteligentes\":\"智慧 Loop\",\"Move Cue to Loop In\":\"Cue 移至 Loop 起點\",\"Cue 移至 Loop 起点\":\"Cue 移至 Loop 起點\",\"Cue 移至 Loop 起點\":\"Cue 移至 Loop 起點\",\"Mover Cue al Loop In\":\"Cue 移至 Loop 起點\",\"Hot Cue Countdown\":\"熱標拍數倒數\",\"Cuenta atrás de Hot Cue\":\"熱標拍數倒數\",\"Collection Browse Behavior\":\"曲庫瀏覽方式\",\"曲库浏览方式\":\"曲庫瀏覽方式\",\"曲庫瀏覽方式\":\"曲庫瀏覽方式\",\"Comportamiento al explorar la colección\":\"曲庫瀏覽方式\",\"Track Overview Style\":\"曲目概覽樣式\",\"曲目概览样式\":\"曲目概覽樣式\",\"曲目概覽樣式\":\"曲目概覽樣式\",\"Estilo del resumen de pista\":\"曲目概覽樣式\",\"Stems List\":\"Stems 分軌列表\",\"Stems 分轨列表\":\"Stems 分軌列表\",\"Stems 分軌列表\":\"Stems 分軌列表\",\"Lista de Stems\":\"Stems 分軌列表\",\"Contour\":\"交叉推桿曲線\",\"Curva\":\"交叉推桿曲線\",\"X-Fader Cut In Length Left\":\"交叉推桿左側切入行程\",\"交叉推子左侧切入行程\":\"交叉推桿左側切入行程\",\"交叉推桿左側切入行程\":\"交叉推桿左側切入行程\",\"Corte del crossfader izquierdo\":\"交叉推桿左側切入行程\",\"X-Fader Cut In Length Right\":\"交叉推桿右側切入行程\",\"交叉推子右侧切入行程\":\"交叉推桿右側切入行程\",\"交叉推桿右側切入行程\":\"交叉推桿右側切入行程\",\"Corte del crossfader derecho\":\"交叉推桿右側切入行程\",\"EQ Type\":\"等化器類型\",\"均衡器类型\":\"等化器類型\",\"等化器類型\":\"等化器類型\",\"Tipo de EQ\":\"等化器類型\",\"ISO EQ Low Xover\":\"ISO 低頻分頻點\",\"ISO 低频分频点\":\"ISO 低頻分頻點\",\"ISO 低頻分頻點\":\"ISO 低頻分頻點\",\"Corte bajo del EQ ISO\":\"ISO 低頻分頻點\",\"ISO EQ High Xover\":\"ISO 高頻分頻點\",\"ISO 高频分频点\":\"ISO 高頻分頻點\",\"ISO 高頻分頻點\":\"ISO 高頻分頻點\",\"Corte alto del EQ ISO\":\"ISO 高頻分頻點\",\"Filter Resonance\":\"濾波器諧振\",\"滤波器谐振\":\"濾波器諧振\",\"濾波器諧振\":\"濾波器諧振\",\"Resonancia del filtro\":\"濾波器諧振\",\"Filter Extreme Type\":\"濾波極值行為\",\"滤波极值行为\":\"濾波極值行為\",\"濾波極值行為\":\"濾波極值行為\",\"Tipo de extremo del filtro\":\"濾波極值行為\",\"Aux EQ\":\"Aux 等化器\",\"Aux 均衡器\":\"Aux 等化器\",\"Aux 等化器\":\"Aux 等化器\",\"EQ de Aux\":\"Aux 等化器\",\"Smart Headphone Cue\":\"智慧耳機監聽\",\"智能耳机监听\":\"智慧耳機監聽\",\"智慧耳機監聽\":\"智慧耳機監聽\",\"Cue de auriculares inteligente\":\"智慧耳機監聽\",\"Split Cue Output\":\"分離監聽輸出\",\"分离监听输出\":\"分離監聽輸出\",\"分離監聽輸出\":\"分離監聽輸出\",\"Salida de Cue dividido\":\"分離監聽輸出\",\"Sum Main Out to Mono\":\"主輸出合併單聲道\",\"主输出合并单声道\":\"主輸出合併單聲道\",\"主輸出合併單聲道\":\"主輸出合併單聲道\",\"Salida master en mono\":\"主輸出合併單聲道\",\"BPM Effects\":\"節拍效果 (BPM FX)\",\"节拍效果 (BPM FX)\":\"節拍效果 (BPM FX)\",\"節拍效果 (BPM FX)\":\"節拍效果 (BPM FX)\",\"Efectos BPM\":\"節拍效果 (BPM FX)\",\"Effect Select Behavior\":\"效果切換行為\",\"效果切换行为\":\"效果切換行為\",\"效果切換行為\":\"效果切換行為\",\"Comportamiento al elegir efecto\":\"效果切換行為\",\"Mirror Favorite FX Banks\":\"鏡像常用效果組\",\"镜像常用效果组\":\"鏡像常用效果組\",\"鏡像常用效果組\":\"鏡像常用效果組\",\"Reflejar bancos de FX favoritos\":\"鏡像常用效果組\",\"Sweep Effects\":\"濾波效果 (Sweep FX)\",\"滤波效果 (Sweep FX)\":\"濾波效果 (Sweep FX)\",\"濾波效果 (Sweep FX)\":\"濾波效果 (Sweep FX)\",\"Efectos de barrido\":\"濾波效果 (Sweep FX)\",\"FX Noise Volume\":\"Noise 效果音量\",\"Noise 效果音量\":\"Noise 效果音量\",\"Volumen del ruido de FX\":\"Noise 效果音量\",\"Fader Effects\":\"推桿效果 (Fader FX)\",\"推子效果 (Fader FX)\":\"推桿效果 (Fader FX)\",\"推桿效果 (Fader FX)\":\"推桿效果 (Fader FX)\",\"Efectos de fader\":\"推桿效果 (Fader FX)\",\"Disarm After Trigger\":\"觸發後自動解除\",\"触发后自动解除\":\"觸發後自動解除\",\"觸發後自動解除\":\"觸發後自動解除\",\"Desarmar tras disparar\":\"觸發後自動解除\",\"Reset Effects to Default Settings\":\"恢復效果預設設定\",\"恢复效果默认设置\":\"恢復效果預設設定\",\"恢復效果預設設定\":\"恢復效果預設設定\",\"Restablecer efectos a valores predeterminados\":\"恢復效果預設設定\",\"Jump −\":\"跳拍 −\",\"跳拍 −\":\"跳拍 −\",\"Salto −\":\"跳拍 −\",\"Jump +\":\"跳拍 +\",\"跳拍 +\":\"跳拍 +\",\"Salto +\":\"跳拍 +\",\"Sweep FX\":\"濾波效果\",\"滤波效果\":\"濾波效果\",\"濾波效果\":\"濾波效果\",\"FX de barrido\":\"濾波效果\",\"Resonance\":\"諧振\",\"谐振\":\"諧振\",\"諧振\":\"諧振\",\"Resonancia\":\"諧振\",\"PX Delay Time Mode\":\"先鋒效果延遲模式 (PX)\",\"先锋效果延时模式 (PX)\":\"先鋒效果延遲模式 (PX)\",\"先鋒效果延遲模式 (PX)\":\"先鋒效果延遲模式 (PX)\",\"Modo de tiempo de delay PX\":\"先鋒效果延遲模式 (PX)\",\"PX Delay Time (ms)\":\"先鋒效果延遲 (ms)\",\"先锋效果延时 (ms)\":\"先鋒效果延遲 (ms)\",\"先鋒效果延遲 (ms)\":\"先鋒效果延遲 (ms)\",\"Tiempo de delay PX (ms)\":\"先鋒效果延遲 (ms)\",\"Spiral / Pitch Echo / Dub Echo only; stock Beat FX stay in beats\":\"僅作用於 Spiral / Pitch Echo / Dub Echo；原廠效果仍依節拍同步\",\"仅作用于 Spiral / Pitch Echo / Dub Echo；原厂效果仍按节拍同步\":\"僅作用於 Spiral / Pitch Echo / Dub Echo；原廠效果仍依節拍同步\",\"僅作用於 Spiral / Pitch Echo / Dub Echo；原廠效果仍依節拍同步\":\"僅作用於 Spiral / Pitch Echo / Dub Echo；原廠效果仍依節拍同步\",\"Solo Spiral / Pitch Echo / Dub Echo; los Beat FX originales siguen en beats\":\"僅作用於 Spiral / Pitch Echo / Dub Echo；原廠效果仍依節拍同步\",\"Default (Off)\":\"預設（關閉）\",\"默认（关闭）\":\"預設（關閉）\",\"預設（關閉）\":\"預設（關閉）\",\"Predeterminado (desactivado)\":\"預設（關閉）\",\"Milliseconds (ms)\":\"毫秒（ms）\",\"毫秒（ms）\":\"毫秒（ms）\",\"Milisegundos\":\"毫秒（ms）\",\"Time (ms)\":\"時間（ms）\",\"时间（ms）\":\"時間（ms）\",\"時間（ms）\":\"時間（ms）\",\"Tiempo (ms)\":\"時間（ms）\",\"OFFLINE · \":\"離線 · \",\"离线 · \":\"離線 · \",\"離線 · \":\"離線 · \",\"SIN CONEXIÓN · \":\"離線 · \",\"REMOTE\":\"僅曲目資訊\",\"仅曲目信息\":\"僅曲目資訊\",\"僅曲目資訊\":\"僅曲目資訊\",\"REMOTO\":\"僅曲目資訊\",\"OVERVIEW\":\"概覽波形\",\"概览波形\":\"概覽波形\",\"概覽波形\":\"概覽波形\",\"RESUMEN\":\"概覽波形\",\"Loading…\":\"正在載入…\",\"Layer A\":\"Layer A\",\"Layer B\":\"Layer B\",\"Deck 3/4\":\"碟機 3/4\",\"碟机 3/4\":\"碟機 3/4\",\"碟機 3/4\":\"碟機 3/4\",\"DECK \":\"碟機 \",\"碟机 \":\"碟機 \",\"碟機 \":\"碟機 \",\"PLAYER \":\"碟機 \",\"REPRODUCTOR \":\"碟機 \",\"ENGINE CONNECT\":\"ENGINE CONNECT\",\"CHANNEL ASSIGNMENT\":\"通道分配\",\"通道分配\":\"通道分配\",\"ASIGNACIÓN DE CANALES\":\"通道分配\",\"None\":\"無\",\"无\":\"無\",\"無\":\"無\",\"Ninguno\":\"無\",\"MUTE\":\"靜音\",\"静音\":\"靜音\",\"靜音\":\"靜音\",\"LATCH\":\"鎖定\",\"锁定\":\"鎖定\",\"鎖定\":\"鎖定\",\"Extreme Type\":\"濾波極值行為\",\"Tipo de extremo\":\"濾波極值行為\",\"Volume\":\"音量\",\"音量\":\"音量\",\"Volumen\":\"音量\",\"Crossfader\":\"交叉推桿\",\"Crossfader Reverse\":\"反轉交叉推桿\",\"反转交叉推子\":\"反轉交叉推桿\",\"反轉交叉推桿\":\"反轉交叉推桿\",\"Invertir crossfader\":\"反轉交叉推桿\",\"Microphone\":\"麥克風\",\"Micrófono\":\"麥克風\",\"Output\":\"輸出\",\"输出\":\"輸出\",\"輸出\":\"輸出\",\"Salida\":\"輸出\",\"Computer\":\"電腦\",\"电脑\":\"電腦\",\"電腦\":\"電腦\",\"Ordenador\":\"電腦\",\"Crossfader Assign\":\"交叉推桿分配\",\"交叉推子分配\":\"交叉推桿分配\",\"交叉推桿分配\":\"交叉推桿分配\",\"Asignación al crossfader\":\"交叉推桿分配\",\"FX Assign\":\"效果器分配\",\"效果器分配\":\"效果器分配\",\"Asignación de FX\":\"效果器分配\",\"X-Fader Contour\":\"交叉推桿曲線\",\"Fader Start Left\":\"左側推桿啟動\",\"左侧推子启动\":\"左側推桿啟動\",\"左側推桿啟動\":\"左側推桿啟動\",\"Fader Start izquierdo\":\"左側推桿啟動\",\"Fader Start Right\":\"右側推桿啟動\",\"右侧推子启动\":\"右側推桿啟動\",\"右側推桿啟動\":\"右側推桿啟動\",\"Fader Start derecho\":\"右側推桿啟動\",\"General\":\"一般\",\"常规\":\"一般\",\"一般\":\"一般\",\"Routing\":\"輸出路由\",\"输出路由\":\"輸出路由\",\"輸出路由\":\"輸出路由\",\"Enrutamiento\":\"輸出路由\",\"Main VU Meter\":\"主輸出電平表\",\"主输出电平表\":\"主輸出電平表\",\"主輸出電平表\":\"主輸出電平表\",\"Vúmetro master\":\"主輸出電平表\",\"Main Output Boost\":\"主輸出增益\",\"主输出增益\":\"主輸出增益\",\"主輸出增益\":\"主輸出增益\",\"Refuerzo de la salida master\":\"主輸出增益\",\"Send to Zone Out\":\"傳送至副區輸出\",\"发送至副区输出\":\"傳送至副區輸出\",\"傳送至副區輸出\":\"傳送至副區輸出\",\"Enviar a salida de zona\":\"傳送至副區輸出\",\"Anti-Feedback\":\"回授抑制\",\"啸叫抑制\":\"回授抑制\",\"回授抑制\":\"回授抑制\",\"Antirrealimentación\":\"回授抑制\",\"Feedback Suppressor\":\"回授抑制\",\"Supresor de realimentación\":\"回授抑制\",\"Talkover Level\":\"Talkover 衰減量\",\"Talkover 衰减量\":\"Talkover 衰減量\",\"Talkover 衰減量\":\"Talkover 衰減量\",\"Nivel de Talkover\":\"Talkover 衰減量\",\"Talkover Resume\":\"Talkover 恢復速度\",\"Talkover 恢复速度\":\"Talkover 恢復速度\",\"Talkover 恢復速度\":\"Talkover 恢復速度\",\"Recuperación de Talkover\":\"Talkover 恢復速度\",\"Send to\":\"傳送至\",\"发送至\":\"傳送至\",\"傳送至\":\"傳送至\",\"Enviar a\":\"傳送至\",\"Send to Speakers\":\"傳送至主喇叭\",\"发送至主音箱\":\"傳送至主喇叭\",\"傳送至主喇叭\":\"傳送至主喇叭\",\"Enviar a altavoces\":\"傳送至主喇叭\",\"Send to Booth\":\"傳送至監聽喇叭\",\"发送至监听音箱\":\"傳送至監聽喇叭\",\"傳送至監聽喇叭\":\"傳送至監聽喇叭\",\"Enviar a cabina\":\"傳送至監聽喇叭\",\"Send to Booth & Speakers\":\"傳送至監聽與主喇叭\",\"发送至监听与主音箱\":\"傳送至監聽與主喇叭\",\"傳送至監聽與主喇叭\":\"傳送至監聽與主喇叭\",\"Enviar a cabina y altavoces\":\"傳送至監聽與主喇叭\",\"Send to Headphones\":\"傳送至耳機\",\"发送至耳机\":\"傳送至耳機\",\"傳送至耳機\":\"傳送至耳機\",\"Enviar a auriculares\":\"傳送至耳機\",\"Send to Zone\":\"傳送至副區\",\"发送至副区\":\"傳送至副區\",\"傳送至副區\":\"傳送至副區\",\"Enviar a zona\":\"傳送至副區\",\"View %1\":\"視圖 %1\",\"视图 %1\":\"視圖 %1\",\"視圖 %1\":\"視圖 %1\",\"Vista %1\":\"視圖 %1\",\"Dismiss\":\"關閉\",\"Descartar\":\"關閉\",\"Authorize\":\"授權\",\"授权\":\"授權\",\"授權\":\"授權\",\"Autorizar\":\"授權\",\"Start your journey\":\"開始使用\",\"开始使用\":\"開始使用\",\"開始使用\":\"開始使用\",\"Empezar\":\"開始使用\",\"Clear Stem Render Queue?\":\"清空 Stems 分軌佇列？\",\"清空 Stems 分轨队列？\":\"清空 Stems 分軌佇列？\",\"清空 Stems 分軌佇列？\":\"清空 Stems 分軌佇列？\",\"¿Vaciar la cola de Stems?\":\"清空 Stems 分軌佇列？\",\"Clearing the render will clear queued stem tracks and stop any rendering in progress.\":\"清空後將移除排隊中的曲目並停止目前進行中的 Stems 分軌。\",\"清空后将移除排队中的曲目并停止当前正在进行的 Stems 分轨。\":\"清空後將移除排隊中的曲目並停止目前進行中的 Stems 分軌。\",\"清空後將移除排隊中的曲目並停止目前進行中的 Stems 分軌。\":\"清空後將移除排隊中的曲目並停止目前進行中的 Stems 分軌。\",\"Vaciar la cola eliminará las pistas de Stems en espera y detendrá cualquier renderizado en curso.\":\"清空後將移除排隊中的曲目並停止目前進行中的 Stems 分軌。\",\"Please connect to the internet to sync the time.\":\"請連線至網路以同步時間。\",\"请连接网络以同步时间。\":\"請連線至網路以同步時間。\",\"請連線至網路以同步時間。\":\"請連線至網路以同步時間。\",\"Conéctate a internet para sincronizar la hora.\":\"請連線至網路以同步時間。\",\"Failed to set Time Zone.\":\"設定時區失敗。\",\"设置时区失败。\":\"設定時區失敗。\",\"設定時區失敗。\":\"設定時區失敗。\",\"No se pudo ajustar la zona horaria.\":\"設定時區失敗。\",\"Deck 1\":\"碟機 1\",\"碟机 1\":\"碟機 1\",\"碟機 1\":\"碟機 1\",\"Deck 2\":\"碟機 2\",\"碟机 2\":\"碟機 2\",\"碟機 2\":\"碟機 2\",\"Deck 3\":\"碟機 3\",\"碟机 3\":\"碟機 3\",\"碟機 3\":\"碟機 3\",\"Deck 4\":\"碟機 4\",\"碟机 4\":\"碟機 4\",\"碟機 4\":\"碟機 4\",\"Channel 1\":\"通道 1\",\"通道 1\":\"通道 1\",\"Canal 1\":\"通道 1\",\"Channel 2\":\"通道 2\",\"通道 2\":\"通道 2\",\"Canal 2\":\"通道 2\",\"Channel 3\":\"通道 3\",\"通道 3\":\"通道 3\",\"Canal 3\":\"通道 3\",\"Channel 4\":\"通道 4\",\"通道 4\":\"通道 4\",\"Canal 4\":\"通道 4\",\"Ch 1\":\"通道 1\",\"Can 1\":\"通道 1\",\"Ch 2\":\"通道 2\",\"Can 2\":\"通道 2\",\"Ch 3\":\"通道 3\",\"Can 3\":\"通道 3\",\"Ch 4\":\"通道 4\",\"Can 4\":\"通道 4\",\"Classic\":\"經典\",\"经典\":\"經典\",\"經典\":\"經典\",\"Clásico\":\"經典\",\"Wave\":\"波形模式\",\"波形模式\":\"波形模式\",\"Onda\":\"波形模式\",\"Art\":\"封面模式\",\"封面模式\":\"封面模式\",\"Carátula\":\"封面模式\",\"Single\":\"單層\",\"单层\":\"單層\",\"單層\":\"單層\",\"Simple\":\"單層\",\"Dual (Stacked)\":\"雙層（上下）\",\"双层（上下）\":\"雙層（上下）\",\"雙層（上下）\":\"雙層（上下）\",\"Doble (apilado)\":\"雙層（上下）\",\"Dual (Grouped)\":\"雙層（並排）\",\"双层（并排）\":\"雙層（並排）\",\"雙層（並排）\":\"雙層（並排）\",\"Doble (agrupado)\":\"雙層（並排）\",\"Dual\":\"雙軌\",\"双轨\":\"雙軌\",\"雙軌\":\"雙軌\",\"Doble\":\"雙軌\",\"Quad\":\"四軌\",\"四轨\":\"四軌\",\"四軌\":\"四軌\",\"Cuádruple\":\"四軌\",\"2 Decks\":\"2 軌\",\"2 轨\":\"2 軌\",\"2 軌\":\"2 軌\",\"2 decks\":\"2 軌\",\"4 Decks\":\"4 軌\",\"4 轨\":\"4 軌\",\"4 軌\":\"4 軌\",\"4 decks\":\"4 軌\",\"2 Waveforms\":\"2 條波形\",\"2 条波形\":\"2 條波形\",\"2 條波形\":\"2 條波形\",\"2 ondas\":\"2 條波形\",\"4 Waveforms\":\"4 條波形\",\"4 条波形\":\"4 條波形\",\"4 條波形\":\"4 條波形\",\"4 ondas\":\"4 條波形\",\"Horizontal\":\"橫向\",\"横向\":\"橫向\",\"橫向\":\"橫向\",\"Vertical\":\"縱向\",\"纵向\":\"縱向\",\"縱向\":\"縱向\",\"Regular\":\"正常\",\"正常\":\"正常\",\"Sin cambiar\":\"正常\",\"Swapped\":\"互換\",\"互换\":\"互換\",\"互換\":\"互換\",\"Intercambiado\":\"互換\",\"Save to my drive\":\"儲存至隨身碟\",\"保存到 U 盘\":\"儲存至隨身碟\",\"儲存至隨身碟\":\"儲存至隨身碟\",\"Guardar en mi unidad\":\"儲存至隨身碟\",\"Saved\":\"已儲存\",\"已保存\":\"已儲存\",\"已儲存\":\"已儲存\",\"Guardado\":\"已儲存\",\"Load drive profile to device?\":\"將隨身碟中的設定檔載入至本機？\",\"将 U 盘中的配置加载到本机？\":\"將隨身碟中的設定檔載入至本機？\",\"將隨身碟中的設定檔載入至本機？\":\"將隨身碟中的設定檔載入至本機？\",\"¿Cargar en el dispositivo el perfil de la unidad?\":\"將隨身碟中的設定檔載入至本機？\",\"Normal\":\"標準\",\"Instant\":\"立即\",\"Instantáneo\":\"立即\",\"Motor Torque\":\"轉盤扭力\",\"转盘扭矩\":\"轉盤扭力\",\"轉盤扭力\":\"轉盤扭力\",\"Par del motor\":\"轉盤扭力\",\"Cue Position\":\"Cue 點\",\"Cue 点\":\"Cue 點\",\"Cue 點\":\"Cue 點\",\"Posición Cue\":\"Cue 點\",\"Track Start\":\"曲目開頭\",\"曲目开头\":\"曲目開頭\",\"曲目開頭\":\"曲目開頭\",\"Inicio de pista\":\"曲目開頭\",\"Censor\":\"消音倒放\",\"消音倒放\":\"消音倒放\",\"Acapella/Instrumental FX\":\"人聲/伴奏分軌效果\",\"人声/伴奏分轨效果\":\"人聲/伴奏分軌效果\",\"人聲/伴奏分軌效果\":\"人聲/伴奏分軌效果\",\"FX Acapella/Instrumental\":\"人聲/伴奏分軌效果\",\"Primary\":\"主按鈕\",\"主按钮\":\"主按鈕\",\"主按鈕\":\"主按鈕\",\"Principal\":\"主按鈕\",\"Min\":\"最低\",\"最低\":\"最低\",\"Mín.\":\"最低\",\"Bar\":\"小節\",\"小节\":\"小節\",\"小節\":\"小節\",\"Compás\":\"小節\",\"Beat\":\"節拍\",\"节拍\":\"節拍\",\"節拍\":\"節拍\",\"Tempo\":\"速度\",\"速度\":\"速度\",\"Toggle\":\"直接切換\",\"直接切换\":\"直接切換\",\"直接切換\":\"直接切換\",\"Alternar\":\"直接切換\",\"Shift Disable\":\"Shift 關閉\",\"Shift 关闭\":\"Shift 關閉\",\"Shift 關閉\":\"Shift 關閉\",\"Desactivar con Shift\":\"Shift 關閉\",\"Pitch Bend\":\"變速微調\",\"变速微调\":\"變速微調\",\"變速微調\":\"變速微調\",\"Range\":\"變速範圍\",\"Rango\":\"變速範圍\",\"Fixed\":\"固定\",\"固定\":\"固定\",\"Fijo\":\"固定\",\"Progressive\":\"漸進\",\"渐进\":\"漸進\",\"漸進\":\"漸進\",\"Progresivo\":\"漸進\",\"Strict\":\"嚴格\",\"严格\":\"嚴格\",\"嚴格\":\"嚴格\",\"Estricto\":\"嚴格\",\"Fuzzy\":\"寬鬆\",\"宽松\":\"寬鬆\",\"寬鬆\":\"寬鬆\",\"Aproximado\":\"寬鬆\",\"Momentary\":\"按住播放\",\"按住播放\":\"按住播放\",\"Momentáneo\":\"按住播放\",\"Trigger\":\"觸發\",\"触发\":\"觸發\",\"觸發\":\"觸發\",\"Disparo\":\"觸發\",\"Reloop\":\"重新循環\",\"重新循环\":\"重新循環\",\"重新循環\":\"重新循環\",\"Disable\":\"停用\",\"停用\":\"停用\",\"Desactivar\":\"停用\",\"Enable\":\"僅啟用\",\"仅激活\":\"僅啟用\",\"僅啟用\":\"僅啟用\",\"Activar\":\"僅啟用\",\"Filename\":\"檔案名稱\",\"文件名\":\"檔案名稱\",\"檔案名稱\":\"檔案名稱\",\"Nombre de archivo\":\"檔案名稱\",\"Metadata\":\"內嵌標籤\",\"内嵌标签\":\"內嵌標籤\",\"內嵌標籤\":\"內嵌標籤\",\"Metadatos\":\"內嵌標籤\",\"Static\":\"靜態\",\"静态\":\"靜態\",\"靜態\":\"靜態\",\"Estático\":\"靜態\",\"Dynamic\":\"動態\",\"动态\":\"動態\",\"動態\":\"動態\",\"Dinámico\":\"動態\",\"Beat Phase\":\"節拍相位\",\"节拍相位\":\"節拍相位\",\"節拍相位\":\"節拍相位\",\"Fase del beat\":\"節拍相位\",\"Beat Keeper\":\"四拍指示\",\"四拍指示\":\"四拍指示\",\"Half\":\"半幅\",\"半幅\":\"半幅\",\"Mitad\":\"半幅\",\"Full\":\"全幅\",\"全幅\":\"全幅\",\"Completo\":\"全幅\",\"Long Press\":\"長按\",\"长按\":\"長按\",\"長按\":\"長按\",\"Pulsación larga\":\"長按\",\"Sharps\":\"升記號 (♯)\",\"升号 (♯)\":\"升記號 (♯)\",\"升記號 (♯)\":\"升記號 (♯)\",\"Sostenidos\":\"升記號 (♯)\",\"Flats\":\"降記號 (♭)\",\"降号 (♭)\":\"降記號 (♭)\",\"降記號 (♭)\":\"降記號 (♭)\",\"Bemoles\":\"降記號 (♭)\",\"Match\":\"完全相同\",\"完全相同\":\"完全相同\",\"Compatible\":\"相容調性\",\"兼容调性\":\"相容調性\",\"相容調性\":\"相容調性\",\"Smart\":\"智慧\",\"智能\":\"智慧\",\"智慧\":\"智慧\",\"Inteligente\":\"智慧\",\"15m\":\"15 分鐘\",\"15 分钟\":\"15 分鐘\",\"15 分鐘\":\"15 分鐘\",\"15 min\":\"15 分鐘\",\"30m\":\"30 分鐘\",\"30 分钟\":\"30 分鐘\",\"30 分鐘\":\"30 分鐘\",\"30 min\":\"30 分鐘\",\"60m\":\"60 分鐘\",\"60 分钟\":\"60 分鐘\",\"60 分鐘\":\"60 分鐘\",\"60 min\":\"60 分鐘\",\"MPCe LED Bloom\":\"MPCe 打擊墊光暈\",\"MPCe 打击垫光晕\":\"MPCe 打擊墊光暈\",\"MPCe 打擊墊光暈\":\"MPCe 打擊墊光暈\",\"Remove Stems Support\":\"移除 Stems 分軌組件\",\"移除 Stems 分轨组件\":\"移除 Stems 分軌組件\",\"移除 Stems 分軌組件\":\"移除 Stems 分軌組件\",\"Quitar soporte de Stems\":\"移除 Stems 分軌組件\",\"Download Stems Support\":\"下載 Stems 分軌組件\",\"下载 Stems 分轨组件\":\"下載 Stems 分軌組件\",\"下載 Stems 分軌組件\":\"下載 Stems 分軌組件\",\"Descargar soporte de Stems\":\"下載 Stems 分軌組件\",\"Remove\":\"移除\",\"移除\":\"移除\",\"Quitar\":\"移除\",\"Download\":\"下載\",\"下载\":\"下載\",\"下載\":\"下載\",\"Descargar\":\"下載\",\"Main\":\"主輸出\",\"主输出\":\"主輸出\",\"主輸出\":\"主輸出\",\"Master\":\"主輸出\",\"Channel\":\"通道\",\"Canal\":\"通道\",\"Playlist Deck Crossfade Time\":\"歌單混音過渡時間\",\"歌单混音过渡时间\":\"歌單混音過渡時間\",\"歌單混音過渡時間\":\"歌單混音過渡時間\",\"Tiempo de crossfade del Playlist Deck\":\"歌單混音過渡時間\",\"Isolate\":\"隔離 (ISO)\",\"隔离 (ISO)\":\"隔離 (ISO)\",\"隔離 (ISO)\":\"隔離 (ISO)\",\"Aislar\":\"隔離 (ISO)\",\"Invert\":\"左右反轉\",\"左右反转\":\"左右反轉\",\"左右反轉\":\"左右反轉\",\"Invertir\":\"左右反轉\",\"Kill\":\"完全靜音\",\"完全静音\":\"完全靜音\",\"完全靜音\":\"完全靜音\",\"Bleed\":\"保留直通\",\"保留直通\":\"保留直通\",\"Fader Echo Beats\":\"推桿回音拍數\",\"推子回音拍数\":\"推桿回音拍數\",\"推桿回音拍數\":\"推桿回音拍數\",\"Beats de Fader Echo\":\"推桿回音拍數\",\"Fader Echo Feedback\":\"推桿回音回授\",\"推子回音反馈\":\"推桿回音回授\",\"推桿回音回授\":\"推桿回音回授\",\"Realimentación de Fader Echo\":\"推桿回音回授\",\"Default\":\"恢復預設\",\"Predeterminado\":\"恢復預設\",\"Recall\":\"保留設定\",\"保持设置\":\"保留設定\",\"保留設定\":\"保留設定\",\"Recuperar\":\"保留設定\",\"Fast\":\"快\",\"Rápido\":\"快\",\"Mic Attenuation\":\"麥克風衰減\",\"麦克风衰减\":\"麥克風衰減\",\"麥克風衰減\":\"麥克風衰減\",\"Atenuación del mic\":\"麥克風衰減\",\"Mic 1 Attenuation\":\"麥克風 1 衰減\",\"麦克风 1 衰减\":\"麥克風 1 衰減\",\"麥克風 1 衰減\":\"麥克風 1 衰減\",\"Atenuación del mic 1\":\"麥克風 1 衰減\",\"Mic 2 Attenuation\":\"麥克風 2 衰減\",\"麦克风 2 衰减\":\"麥克風 2 衰減\",\"麥克風 2 衰減\":\"麥克風 2 衰減\",\"Atenuación del mic 2\":\"麥克風 2 衰減\",\"Gate Threshold\":\"噪音門閾值\",\"噪声门阈值\":\"噪音門閾值\",\"噪音門閾值\":\"噪音門閾值\",\"Umbral de puerta\":\"噪音門閾值\",\"Mic 1 Gate Threshold\":\"麥克風 1 噪音門閾值\",\"麦克风 1 噪声门阈值\":\"麥克風 1 噪音門閾值\",\"麥克風 1 噪音門閾值\":\"麥克風 1 噪音門閾值\",\"Umbral de puerta del mic 1\":\"麥克風 1 噪音門閾值\",\"Mic 2 Gate Threshold\":\"麥克風 2 噪音門閾值\",\"麦克风 2 噪声门阈值\":\"麥克風 2 噪音門閾值\",\"麥克風 2 噪音門閾值\":\"麥克風 2 噪音門閾值\",\"Umbral de puerta del mic 2\":\"麥克風 2 噪音門閾值\",\"Talkover Threshold\":\"Talkover 觸發閾值\",\"Talkover 触发阈值\":\"Talkover 觸發閾值\",\"Talkover 觸發閾值\":\"Talkover 觸發閾值\",\"Umbral de Talkover\":\"Talkover 觸發閾值\",\"Mic 1 Talkover Threshold\":\"麥克風 1 Talkover 閾值\",\"麦克风 1 Talkover 阈值\":\"麥克風 1 Talkover 閾值\",\"麥克風 1 Talkover 閾值\":\"麥克風 1 Talkover 閾值\",\"Umbral de Talkover del mic 1\":\"麥克風 1 Talkover 閾值\",\"Mic 2 Talkover Threshold\":\"麥克風 2 Talkover 閾值\",\"麦克风 2 Talkover 阈值\":\"麥克風 2 Talkover 閾值\",\"麥克風 2 Talkover 閾值\":\"麥克風 2 Talkover 閾值\",\"Umbral de Talkover del mic 2\":\"麥克風 2 Talkover 閾值\",\"Mic 1 EQ\":\"麥克風 1 等化器\",\"麦克风 1 均衡器\":\"麥克風 1 等化器\",\"麥克風 1 等化器\":\"麥克風 1 等化器\",\"EQ del mic 1\":\"麥克風 1 等化器\",\"Mic 2 EQ\":\"麥克風 2 等化器\",\"麦克风 2 均衡器\":\"麥克風 2 等化器\",\"麥克風 2 等化器\":\"麥克風 2 等化器\",\"EQ del mic 2\":\"麥克風 2 等化器\",\"EQ\":\"等化器 (EQ)\",\"均衡器 (EQ)\":\"等化器 (EQ)\",\"等化器 (EQ)\":\"等化器 (EQ)\",\"Mic Effects\":\"麥克風效果組\",\"麦克风效果组\":\"麥克風效果組\",\"麥克風效果組\":\"麥克風效果組\",\"Efectos de micrófono\":\"麥克風效果組\",\"Mic FX\":\"麥克風效果\",\"麦克风效果\":\"麥克風效果\",\"麥克風效果\":\"麥克風效果\",\"FX de micrófono\":\"麥克風效果\",\"Mic FX Amount\":\"麥克風效果量\",\"麦克风效果量\":\"麥克風效果量\",\"麥克風效果量\":\"麥克風效果量\",\"Cantidad de FX de micrófono\":\"麥克風效果量\",\"Mic FX Select\":\"麥克風效果選擇\",\"麦克风效果选择\":\"麥克風效果選擇\",\"麥克風效果選擇\":\"麥克風效果選擇\",\"Selección de FX de micrófono\":\"麥克風效果選擇\",\"Echo Feedback\":\"Echo 回授\",\"Echo 反馈\":\"Echo 回授\",\"Echo 回授\":\"Echo 回授\",\"Realimentación del eco\":\"Echo 回授\",\"Echo Speed\":\"Echo 速度\",\"Echo 速度\":\"Echo 速度\",\"Velocidad del eco\":\"Echo 速度\",\"Speakers\":\"主喇叭\",\"主音箱\":\"主喇叭\",\"主喇叭\":\"主喇叭\",\"Altavoces\":\"主喇叭\",\"Booth\":\"監聽喇叭\",\"监听音箱\":\"監聽喇叭\",\"監聽喇叭\":\"監聽喇叭\",\"Cabina\":\"監聽喇叭\",\"Headphones\":\"耳機\",\"耳机\":\"耳機\",\"耳機\":\"耳機\",\"Auriculares\":\"耳機\",\"Zone\":\"副區\",\"副区\":\"副區\",\"副區\":\"副區\",\"Zona\":\"副區\",\"Thru\":\"直通\",\"直通\":\"直通\",\"Left\":\"左\",\"左\":\"左\",\"Izquierda\":\"左\",\"Right\":\"右\",\"右\":\"右\",\"Derecha\":\"右\",\"Pre-Fader\":\"推桿前\",\"推子前\":\"推桿前\",\"推桿前\":\"推桿前\",\"Pre-fader\":\"推桿前\",\"Post-Fader\":\"推桿後\",\"推子后\":\"推桿後\",\"推桿後\":\"推桿後\",\"Post-fader\":\"推桿後\",\"Ableton Link Offset\":\"Ableton Link 延遲補償\",\"Ableton Link 延迟补偿\":\"Ableton Link 延遲補償\",\"Ableton Link 延遲補償\":\"Ableton Link 延遲補償\",\"Desfase de Ableton Link\":\"Ableton Link 延遲補償\",\"Connected\":\"已連線\",\"已连接\":\"已連線\",\"已連線\":\"已連線\",\"Conectado\":\"已連線\",\"Not Connected\":\"未連線\",\"未连接\":\"未連線\",\"未連線\":\"未連線\",\"No conectado\":\"未連線\",\"No Internet Connection\":\"無網際網路連線\",\"无互联网连接\":\"無網際網路連線\",\"無網際網路連線\":\"無網際網路連線\",\"Sin conexión a internet\":\"無網際網路連線\",\"No internet connection\":\"無網際網路連線\",\"Strength\":\"訊號強度\",\"信号强度\":\"訊號強度\",\"訊號強度\":\"訊號強度\",\"Intensidad\":\"訊號強度\",\"IP Version 4 Address\":\"IPv4 位址\",\"IPv4 地址\":\"IPv4 位址\",\"IPv4 位址\":\"IPv4 位址\",\"Dirección IPv4\":\"IPv4 位址\",\"Login Credentials\":\"登入憑證\",\"登录凭据\":\"登入憑證\",\"登入憑證\":\"登入憑證\",\"Credenciales de inicio de sesión\":\"登入憑證\",\"Forget\":\"忘記\",\"忘记\":\"忘記\",\"忘記\":\"忘記\",\"Olvidar\":\"忘記\",\"Preferred Networks\":\"慣用網路\",\"首选网络\":\"慣用網路\",\"慣用網路\":\"慣用網路\",\"Redes preferidas\":\"慣用網路\",\"Available Networks\":\"可用網路\",\"可用网络\":\"可用網路\",\"可用網路\":\"可用網路\",\"Redes disponibles\":\"可用網路\",\"Searching for wireless networks\":\"正在搜尋無線網路\",\"正在搜索无线网络\":\"正在搜尋無線網路\",\"正在搜尋無線網路\":\"正在搜尋無線網路\",\"Buscando redes inalámbricas\":\"正在搜尋無線網路\",\"Wi-Fi is currently disabled.<br />To see available networks, first enable Wi-Fi.\":\"Wi-Fi 目前已關閉。<br />請先開啟 Wi-Fi 以查看可用網路。\",\"Wi-Fi 当前已关闭。<br />请先开启 Wi-Fi 以查看可用网络。\":\"Wi-Fi 目前已關閉。<br />請先開啟 Wi-Fi 以查看可用網路。\",\"Wi-Fi 目前已關閉。<br />請先開啟 Wi-Fi 以查看可用網路。\":\"Wi-Fi 目前已關閉。<br />請先開啟 Wi-Fi 以查看可用網路。\",\"El Wi-Fi está desactivado.<br />Para ver las redes disponibles, activa primero el Wi-Fi.\":\"Wi-Fi 目前已關閉。<br />請先開啟 Wi-Fi 以查看可用網路。\",\"Ensure you are connected to Wi-Fi to receive the latest updates and features\":\"請連線至 Wi-Fi 以取得最新更新與功能\",\"请连接 Wi-Fi 以获取最新更新与功能\":\"請連線至 Wi-Fi 以取得最新更新與功能\",\"請連線至 Wi-Fi 以取得最新更新與功能\":\"請連線至 Wi-Fi 以取得最新更新與功能\",\"Conéctate al Wi-Fi para recibir las últimas actualizaciones y funciones\":\"請連線至 Wi-Fi 以取得最新更新與功能\",\"Failed to connect to Wi-Fi network.\":\"連線至 Wi-Fi 網路失敗。\",\"连接 Wi-Fi 网络失败。\":\"連線至 Wi-Fi 網路失敗。\",\"連線至 Wi-Fi 網路失敗。\":\"連線至 Wi-Fi 網路失敗。\",\"No se pudo conectar a la red Wi-Fi.\":\"連線至 Wi-Fi 網路失敗。\",\"Password was not accepted.\":\"密碼不正確。\",\"密码不正确。\":\"密碼不正確。\",\"密碼不正確。\":\"密碼不正確。\",\"La contraseña no es correcta.\":\"密碼不正確。\",\"Lost connection to Wi-Fi network.\":\"Wi-Fi 網路連線已中斷。\",\"Wi-Fi 网络连接已断开。\":\"Wi-Fi 網路連線已中斷。\",\"Wi-Fi 網路連線已中斷。\":\"Wi-Fi 網路連線已中斷。\",\"Se ha perdido la conexión con la red Wi-Fi.\":\"Wi-Fi 網路連線已中斷。\",\"Paired Player\":\"雙碟機配對\",\"双碟机配对\":\"雙碟機配對\",\"雙碟機配對\":\"雙碟機配對\",\"Reproductor emparejado\":\"雙碟機配對\",\"Paired Player: this player's active layer and the other player's active deck, one lane each\":\"雙碟機配對：本機目前 Layer 與另一台碟機的目前軌各佔一條波形\",\"双碟机配对：本机当前 Layer 与另一台碟机的当前轨各占一条波形\":\"雙碟機配對：本機目前 Layer 與另一台碟機的目前軌各佔一條波形\",\"雙碟機配對：本機目前 Layer 與另一台碟機的目前軌各佔一條波形\":\"雙碟機配對：本機目前 Layer 與另一台碟機的目前軌各佔一條波形\",\"Reproductor emparejado: la capa activa de este reproductor y el deck activo del otro, una franja cada uno\":\"雙碟機配對：本機目前 Layer 與另一台碟機的目前軌各佔一條波形\",\"Paired Player needs 4-Deck Role Auto, 1+3, 2+4, 1 or 2\":\"雙碟機配對需要四軌角色為自動、1+3、2+4、1 或 2\",\"双碟机配对需要四轨角色为自动、1+3、2+4、1 或 2\":\"雙碟機配對需要四軌角色為自動、1+3、2+4、1 或 2\",\"雙碟機配對需要四軌角色為自動、1+3、2+4、1 或 2\":\"雙碟機配對需要四軌角色為自動、1+3、2+4、1 或 2\",\"Reproductor emparejado necesita Rol de 4 decks en Automático, 1+3, 2+4, 1 o 2\":\"雙碟機配對需要四軌角色為自動、1+3、2+4、1 或 2\",\"No paired player\":\"未連接配對碟機\",\"未连接配对碟机\":\"未連接配對碟機\",\"未連接配對碟機\":\"未連接配對碟機\",\"Sin reproductor emparejado\":\"未連接配對碟機\",\"Linked View\":\"聯機視圖\",\"联机视图\":\"聯機視圖\",\"聯機視圖\":\"聯機視圖\",\"Vista vinculada\":\"聯機視圖\",\"Single / Dual layer: Shift + Layer, or Layout > PERFORMANCE LAYOUT > Deck Layout\":\"單層 / 雙層：Shift + Layer，或 版面 > 演出配置 > 碟機排列\",\"单层 / 双层：Shift + Layer，或 布局 > 演出布局 > 碟机排列\":\"單層 / 雙層：Shift + Layer，或 版面 > 演出配置 > 碟機排列\",\"單層 / 雙層：Shift + Layer，或 版面 > 演出配置 > 碟機排列\":\"單層 / 雙層：Shift + Layer，或 版面 > 演出配置 > 碟機排列\",\"Simple / Doble: Shift + Layer, o Disposición > DISPOSICIÓN DE ACTUACIÓN > Disposición de decks\":\"單層 / 雙層：Shift + Layer，或 版面 > 演出配置 > 碟機排列\",\"Stock\":\"原廠\",\"原厂\":\"原廠\",\"原廠\":\"原廠\",\"Original\":\"原廠\",\"Preparing USB…\":\"正在準備 USB…\",\"正在准备 USB…\":\"正在準備 USB…\",\"正在準備 USB…\":\"正在準備 USB…\",\"Preparando el USB…\":\"正在準備 USB…\",\"Loading USB…\":\"隨身碟載入中…\",\"U盘载入中…\":\"隨身碟載入中…\",\"隨身碟載入中…\":\"隨身碟載入中…\",\"Cargando USB…\":\"隨身碟載入中…\",\"Loading SD card…\":\"SD 卡載入中…\",\"SD 卡载入中…\":\"SD 卡載入中…\",\"SD 卡載入中…\":\"SD 卡載入中…\",\"Cargando tarjeta SD…\":\"SD 卡載入中…\",\"Importing rekordbox library…\":\"正在匯入 rekordbox 曲庫…\",\"正在导入 rekordbox 曲库…\":\"正在匯入 rekordbox 曲庫…\",\"正在匯入 rekordbox 曲庫…\":\"正在匯入 rekordbox 曲庫…\",\"Importando la biblioteca de rekordbox…\":\"正在匯入 rekordbox 曲庫…\",\"Opening rekordbox library…\":\"正在開啟 rekordbox 曲庫…\",\"正在打开 rekordbox 曲库…\":\"正在開啟 rekordbox 曲庫…\",\"正在開啟 rekordbox 曲庫…\":\"正在開啟 rekordbox 曲庫…\",\"Abriendo la biblioteca de rekordbox…\":\"正在開啟 rekordbox 曲庫…\",\"Waiting for other decks to finish…\":\"正在等待其他播放機完成…\",\"正在等待其他碟机完成…\":\"正在等待其他播放機完成…\",\"正在等待其他播放機完成…\":\"正在等待其他播放機完成…\",\"Esperando a que terminen los otros decks…\":\"正在等待其他播放機完成…\",\"USB conversion timed out\":\"隨身碟載入逾時\",\"U盘载入超时\":\"隨身碟載入逾時\",\"隨身碟載入逾時\":\"隨身碟載入逾時\",\"Tiempo de espera de carga USB agotado\":\"隨身碟載入逾時\",\"USB conversion failed\":\"隨身碟載入失敗\",\"U盘载入失败\":\"隨身碟載入失敗\",\"隨身碟載入失敗\":\"隨身碟載入失敗\",\"Error al cargar el USB\":\"隨身碟載入失敗\",\"SD card conversion timed out\":\"SD 卡載入逾時\",\"SD 卡载入超时\":\"SD 卡載入逾時\",\"SD 卡載入逾時\":\"SD 卡載入逾時\",\"Tiempo de espera de carga de tarjeta SD agotado\":\"SD 卡載入逾時\",\"SD card conversion failed\":\"SD 卡載入失敗\",\"SD 卡载入失败\":\"SD 卡載入失敗\",\"SD 卡載入失敗\":\"SD 卡載入失敗\",\"Error al cargar la tarjeta SD\":\"SD 卡載入失敗\",\"Output Source\":\"輸出來源\",\"输出来源\":\"輸出來源\",\"輸出來源\":\"輸出來源\",\"Fuente de salida\":\"輸出來源\",\"Settings copy\":\"複製設定\",\"复制设置\":\"複製設定\",\"複製設定\":\"複製設定\",\"Copia de ajustes\":\"複製設定\",\"Copy settings from another deck\":\"從另一台裝置複製設定\",\"从另一台设备复制设置\":\"從另一台裝置複製設定\",\"從另一台裝置複製設定\":\"從另一台裝置複製設定\",\"Copiar ajustes de otro deck\":\"從另一台裝置複製設定\",\"Select a deck\":\"選擇裝置\",\"选择设备\":\"選擇裝置\",\"選擇裝置\":\"選擇裝置\",\"Selecciona un deck\":\"選擇裝置\",\"Copy settings\":\"複製設定\",\"Copiar ajustes\":\"複製設定\",\"Undo last copy\":\"復原上次複製\",\"撤销上次复制\":\"復原上次複製\",\"復原上次複製\":\"復原上次複製\",\"Deshacer última copia\":\"復原上次複製\",\"Stock preferences\":\"原廠偏好設定\",\"原厂偏好设置\":\"原廠偏好設定\",\"原廠偏好設定\":\"原廠偏好設定\",\"Preferencias de fábrica\":\"原廠偏好設定\",\"EngineX settings\":\"EngineX 設定\",\"EngineX 设置\":\"EngineX 設定\",\"EngineX 設定\":\"EngineX 設定\",\"Ajustes de EngineX\":\"EngineX 設定\",\"Skipped settings\":\"已略過的設定\",\"已跳过的设置\":\"已略過的設定\",\"已略過的設定\":\"已略過的設定\",\"Ajustes omitidos\":\"已略過的設定\",\"Engine will restart and playback will stop.\":\"Engine 將重新啟動，播放會停止。\",\"Engine 将重启，播放会停止。\":\"Engine 將重新啟動，播放會停止。\",\"Engine 將重新啟動，播放會停止。\":\"Engine 將重新啟動，播放會停止。\",\"Engine se reiniciará y la reproducción se detendrá.\":\"Engine 將重新啟動，播放會停止。\",\"Player number, role, colours and identity stay on this deck.\":\"保留本機的碟機編號、角色、顏色與身分資訊。\",\"保留本机的碟机编号、角色、颜色和身份信息。\":\"保留本機的碟機編號、角色、顏色與身分資訊。\",\"保留本機的碟機編號、角色、顏色與身分資訊。\":\"保留本機的碟機編號、角色、顏色與身分資訊。\",\"El número de reproductor, rol, colores e identidad se mantienen en este deck.\":\"保留本機的碟機編號、角色、顏色與身分資訊。\",\"Allow settings copy?\":\"允許複製設定？\",\"允许复制设置？\":\"允許複製設定？\",\"允許複製設定？\":\"允許複製設定？\",\"¿Permitir copia de ajustes?\":\"允許複製設定？\",\"Allow this deck to read your preferences once?\":\"允許這台裝置讀取一次偏好設定？\",\"允许这台设备读取一次偏好设置？\":\"允許這台裝置讀取一次偏好設定？\",\"允許這台裝置讀取一次偏好設定？\":\"允許這台裝置讀取一次偏好設定？\",\"¿Permitir que este deck lea tus preferencias una vez?\":\"允許這台裝置讀取一次偏好設定？\",\"Approve the request on the source deck\":\"請在來源裝置上允許此次要求\",\"请在来源设备上允许此次请求\":\"請在來源裝置上允許此次要求\",\"請在來源裝置上允許此次要求\":\"請在來源裝置上允許此次要求\",\"Aprueba la solicitud en el deck de origen\":\"請在來源裝置上允許此次要求\",\"Pause playback before copying or undoing settings\":\"請先暫停播放，再複製或復原設定\",\"请先暂停播放，再复制或撤销设置\":\"請先暫停播放，再複製或復原設定\",\"請先暫停播放，再複製或復原設定\":\"請先暫停播放，再複製或復原設定\",\"Pausa la reproducción antes de copiar o deshacer ajustes\":\"請先暫停播放，再複製或復原設定\",\"Include EngineX settings\":\"包含 EngineX 設定\",\"包含 EngineX 设置\":\"包含 EngineX 設定\",\"包含 EngineX 設定\":\"包含 EngineX 設定\",\"Incluir ajustes de EngineX\":\"包含 EngineX 設定\",\"Previous settings restored\":\"已還原先前的設定\",\"已恢复之前的设置\":\"已還原先前的設定\",\"已還原先前的設定\":\"已還原先前的設定\",\"Ajustes anteriores restaurados\":\"已還原先前的設定\",\"Settings copied\":\"設定已複製\",\"设置已复制\":\"設定已複製\",\"設定已複製\":\"設定已複製\",\"Ajustes copiados\":\"設定已複製\",\"Settings request failed\":\"設定要求失敗\",\"设置请求失败\":\"設定要求失敗\",\"設定要求失敗\":\"設定要求失敗\",\"Error en la solicitud de ajustes\":\"設定要求失敗\",\"Settings request timed out\":\"設定要求逾時\",\"设置请求超时\":\"設定要求逾時\",\"設定要求逾時\":\"設定要求逾時\",\"Tiempo de espera agotado para la solicitud de ajustes\":\"設定要求逾時\",\"Engine did not finish loading the profile\":\"Engine 未能完成載入設定\",\"Engine 未能完成加载设置\":\"Engine 未能完成載入設定\",\"Engine 未能完成載入設定\":\"Engine 未能完成載入設定\",\"Engine no terminó de cargar el perfil\":\"Engine 未能完成載入設定\",\"native preferences are not ready\":\"原廠偏好設定尚未就緒\",\"原厂偏好设置尚未就绪\":\"原廠偏好設定尚未就緒\",\"原廠偏好設定尚未就緒\":\"原廠偏好設定尚未就緒\",\"las preferencias de fábrica no están listas\":\"原廠偏好設定尚未就緒\",\"source is not a discovered EngineX peer\":\"來源裝置已離線，請重新選擇\",\"来源设备已离线，请重新选择\":\"來源裝置已離線，請重新選擇\",\"來源裝置已離線，請重新選擇\":\"來源裝置已離線，請重新選擇\",\"el origen no es un par EngineX detectado\":\"來源裝置已離線，請重新選擇\",\"could not reach source deck\":\"無法連線至來源裝置\",\"无法连接来源设备\":\"無法連線至來源裝置\",\"無法連線至來源裝置\":\"無法連線至來源裝置\",\"no se pudo conectar con el deck de origen\":\"無法連線至來源裝置\",\"source deck cannot accept this request\":\"來源裝置暫時無法接受要求\",\"来源设备暂时无法接受请求\":\"來源裝置暫時無法接受要求\",\"來源裝置暫時無法接受要求\":\"來源裝置暫時無法接受要求\",\"el deck de origen no puede aceptar esta solicitud\":\"來源裝置暫時無法接受要求\",\"settings request expired\":\"複製設定要求已過期\",\"复制设置请求已过期\":\"複製設定要求已過期\",\"複製設定要求已過期\":\"複製設定要求已過期\",\"la solicitud de ajustes ha caducado\":\"複製設定要求已過期\",\"source screen authentication required\":\"來源裝置驗證未完成，請重試\",\"来源设备验证未完成，请重试\":\"來源裝置驗證未完成，請重試\",\"來源裝置驗證未完成，請重試\":\"來源裝置驗證未完成，請重試\",\"se requiere autenticación en la pantalla de origen\":\"來源裝置驗證未完成，請重試\",\"no settings copy to undo\":\"沒有可復原的設定複製\",\"没有可撤销的设置复制\":\"沒有可復原的設定複製\",\"沒有可復原的設定複製\":\"沒有可復原的設定複製\",\"no hay copia de ajustes para deshacer\":\"沒有可復原的設定複製\",\"pause playback before copying or undoing settings\":\"請先暫停播放，再複製或復原設定\",\"pausa la reproducción antes de copiar o deshacer ajustes\":\"請先暫停播放，再複製或復原設定\",\"Engine did not accept every preference; restore the previous settings\":\"Engine 未接受全部設定，請還原先前的設定\",\"Engine 未接受全部设置，请恢复之前的设置\":\"Engine 未接受全部設定，請還原先前的設定\",\"Engine 未接受全部設定，請還原先前的設定\":\"Engine 未接受全部設定，請還原先前的設定\",\"Engine no aceptó todas las preferencias; restaura los ajustes anteriores\":\"Engine 未接受全部設定，請還原先前的設定\",\"settings import failed; undo restores the previous settings\":\"設定匯入失敗，可復原以還原先前的設定\",\"设置导入失败，可撤销以恢复之前的设置\":\"設定匯入失敗，可復原以還原先前的設定\",\"設定匯入失敗，可復原以還原先前的設定\":\"設定匯入失敗，可復原以還原先前的設定\",\"error al importar ajustes; deshacer restaura los ajustes anteriores\":\"設定匯入失敗，可復原以還原先前的設定\",\"select a local USB or SD drive\":\"請選擇本機 USB 或 SD 儲存裝置\",\"请选择本机 USB 或 SD 存储设备\":\"請選擇本機 USB 或 SD 儲存裝置\",\"請選擇本機 USB 或 SD 儲存裝置\":\"請選擇本機 USB 或 SD 儲存裝置\",\"selecciona una unidad local USB o SD\":\"請選擇本機 USB 或 SD 儲存裝置\",\"could not read the native drive profile\":\"無法讀取儲存裝置上的原廠設定\",\"无法读取存储设备上的原厂设置\":\"無法讀取儲存裝置上的原廠設定\",\"無法讀取儲存裝置上的原廠設定\":\"無法讀取儲存裝置上的原廠設定\",\"no se pudo leer el perfil de la unidad nativa\":\"無法讀取儲存裝置上的原廠設定\",\"EngineX profile is missing, invalid or belongs to a different native profile\":\"EngineX 設定檔遺失、無效或與原廠設定不符\",\"EngineX 设置文件缺失、无效或与原厂设置不匹配\":\"EngineX 設定檔遺失、無效或與原廠設定不符\",\"EngineX 設定檔遺失、無效或與原廠設定不符\":\"EngineX 設定檔遺失、無效或與原廠設定不符\",\"el perfil de EngineX falta, no es válido o pertenece a otro perfil nativo\":\"EngineX 設定檔遺失、無效或與原廠設定不符\",\"drive profile changed; review and confirm it again\":\"儲存裝置上的設定已變更，請重新確認\",\"存储设备上的设置已更改，请重新确认\":\"儲存裝置上的設定已變更，請重新確認\",\"儲存裝置上的設定已變更，請重新確認\":\"儲存裝置上的設定已變更，請重新確認\",\"el perfil de la unidad ha cambiado; revísalo y confírmalo de nuevo\":\"儲存裝置上的設定已變更，請重新確認\",\"No Track Loaded\":\"未載入曲目\",\"未加载曲目\":\"未載入曲目\",\"未載入曲目\":\"未載入曲目\",\"No hay pista cargada\":\"未載入曲目\",\"Crossfader Calibration\":\"交叉推桿校準\",\"交叉推子校准\":\"交叉推桿校準\",\"交叉推桿校準\":\"交叉推桿校準\",\"Calibración del crossfader\":\"交叉推桿校準\",\"Slowly and smoothly move the fader from right to left twice. Avoid applying excessive force at either endpoint.\":\"將推桿從右向左緩慢平穩地推動兩次，兩端不要過度用力。\",\"将推子从右向左缓慢平稳地推动两次，两端不要过度用力。\":\"將推桿從右向左緩慢平穩地推動兩次，兩端不要過度用力。\",\"將推桿從右向左緩慢平穩地推動兩次，兩端不要過度用力。\":\"將推桿從右向左緩慢平穩地推動兩次，兩端不要過度用力。\",\"Mueve el fader despacio y con suavidad de derecha a izquierda dos veces. No hagas demasiada fuerza en los extremos.\":\"將推桿從右向左緩慢平穩地推動兩次，兩端不要過度用力。\",\"Log Out\":\"登出\",\"Cerrar sesión\":\"登出\",\"Account in use\":\"帳號使用中\",\"账号正在使用中\":\"帳號使用中\",\"帳號使用中\":\"帳號使用中\",\"Cuenta en uso\":\"帳號使用中\",\"Are you sure you want to discard the recording?\":\"確定要捨棄這段錄音嗎？\",\"确定要丢弃这段录音吗？\":\"確定要捨棄這段錄音嗎？\",\"確定要捨棄這段錄音嗎？\":\"確定要捨棄這段錄音嗎？\",\"¿Seguro que quieres descartar la grabación?\":\"確定要捨棄這段錄音嗎？\",\"Artist\":\"藝人\",\"艺人\":\"藝人\",\"藝人\":\"藝人\",\"Artista\":\"藝人\",\"Authorized\":\"已授權\",\"已授权\":\"已授權\",\"已授權\":\"已授權\",\"Autorizado\":\"已授權\",\"Authorized For Offline Streaming\":\"已授權離線串流\",\"已授权离线流媒体\":\"已授權離線串流\",\"已授權離線串流\":\"已授權離線串流\",\"Autorizado para streaming sin conexión\":\"已授權離線串流\",\"CONNECTION LOST. Reconnect to continue playing playlist.\":\"連線已中斷。重新連線後可繼續播放歌單。\",\"连接已断开。重新连接后可继续播放歌单。\":\"連線已中斷。重新連線後可繼續播放歌單。\",\"連線已中斷。重新連線後可繼續播放歌單。\":\"連線已中斷。重新連線後可繼續播放歌單。\",\"CONEXIÓN PERDIDA. Vuelve a conectar para seguir reproduciendo la lista.\":\"連線已中斷。重新連線後可繼續播放歌單。\",\"CONT.\":\"續播\",\"续播\":\"續播\",\"續播\":\"續播\",\"Checking for update\":\"正在檢查更新\",\"正在检查更新\":\"正在檢查更新\",\"正在檢查更新\":\"正在檢查更新\",\"Buscando actualizaciones\":\"正在檢查更新\",\"Choose your Database\":\"選擇資料庫\",\"选择数据库\":\"選擇資料庫\",\"選擇資料庫\":\"選擇資料庫\",\"Elige tu base de datos\":\"選擇資料庫\",\"Connect your Engine profile to your hardware.\":\"將你的 Engine 帳號與裝置綁定。\",\"将你的 Engine 账号与设备绑定。\":\"將你的 Engine 帳號與裝置綁定。\",\"將你的 Engine 帳號與裝置綁定。\":\"將你的 Engine 帳號與裝置綁定。\",\"Conecta tu perfil de Engine a tu equipo.\":\"將你的 Engine 帳號與裝置綁定。\",\"Current Dropbox database will not be available during the download process.\":\"下載期間目前的 Dropbox 資料庫將無法使用。\",\"下载期间当前的 Dropbox 数据库将不可用。\":\"下載期間目前的 Dropbox 資料庫將無法使用。\",\"下載期間目前的 Dropbox 資料庫將無法使用。\":\"下載期間目前的 Dropbox 資料庫將無法使用。\",\"La base de datos actual de Dropbox no estará disponible durante la descarga.\":\"下載期間目前的 Dropbox 資料庫將無法使用。\",\"Delete Anchor\":\"刪除錨點\",\"删除锚点\":\"刪除錨點\",\"刪除錨點\":\"刪除錨點\",\"Borrar ancla\":\"刪除錨點\",\"Delete local content\":\"刪除本機內容\",\"删除本地内容\":\"刪除本機內容\",\"刪除本機內容\":\"刪除本機內容\",\"Borrar contenido local\":\"刪除本機內容\",\"Destination\":\"目標位置\",\"目标位置\":\"目標位置\",\"目標位置\":\"目標位置\",\"Destino\":\"目標位置\",\"Device Became Inactive\":\"裝置已變為非使用中\",\"设备已变为非活动状态\":\"裝置已變為非使用中\",\"裝置已變為非使用中\":\"裝置已變為非使用中\",\"Dispositivo inactivo\":\"裝置已變為非使用中\",\"Device Type\":\"裝置類型\",\"设备类型\":\"裝置類型\",\"裝置類型\":\"裝置類型\",\"Tipo de dispositivo\":\"裝置類型\",\"Downbeat Left\":\"強拍左移\",\"强拍左移\":\"強拍左移\",\"強拍左移\":\"強拍左移\",\"Downbeat a la izquierda\":\"強拍左移\",\"Downbeat Right\":\"強拍右移\",\"强拍右移\":\"強拍右移\",\"強拍右移\":\"強拍右移\",\"Downbeat a la derecha\":\"強拍右移\",\"Download completed\":\"下載完成\",\"下载完成\":\"下載完成\",\"下載完成\":\"下載完成\",\"Descarga completada\":\"下載完成\",\"Engine DJ Profiles\":\"Engine DJ 帳號\",\"Engine DJ 账号\":\"Engine DJ 帳號\",\"Engine DJ 帳號\":\"Engine DJ 帳號\",\"Perfiles de Engine DJ\":\"Engine DJ 帳號\",\"Engine Library unsupported\":\"不支援此 Engine 曲庫\",\"不支持此 Engine 曲库\":\"不支援此 Engine 曲庫\",\"不支援此 Engine 曲庫\":\"不支援此 Engine 曲庫\",\"Biblioteca no compatible\":\"不支援此 Engine 曲庫\",\"Enter the password for '\":\"輸入密碼：'\",\"输入密码：'\":\"輸入密碼：'\",\"輸入密碼：'\":\"輸入密碼：'\",\"Introduce la contraseña de '\":\"輸入密碼：'\",\"Fader FX\":\"推桿效果\",\"推子效果\":\"推桿效果\",\"推桿效果\":\"推桿效果\",\"FX de fader\":\"推桿效果\",\"Firmware version mismatch\":\"韌體版本不一致\",\"固件版本不一致\":\"韌體版本不一致\",\"韌體版本不一致\":\"韌體版本不一致\",\"Versiones de firmware distintas\":\"韌體版本不一致\",\"Follow Lead Deck\":\"跟隨主導碟機\",\"跟随主导碟机\":\"跟隨主導碟機\",\"跟隨主導碟機\":\"跟隨主導碟機\",\"Seguir al deck líder\":\"跟隨主導碟機\",\"Incompatible Format\":\"格式不相容\",\"格式不兼容\":\"格式不相容\",\"格式不相容\":\"格式不相容\",\"Formato incompatible\":\"格式不相容\",\"Insert Anchor\":\"插入錨點\",\"插入锚点\":\"插入錨點\",\"插入錨點\":\"插入錨點\",\"Insertar ancla\":\"插入錨點\",\"LIBRARY\":\"曲庫\",\"BIBLIOTECA\":\"曲庫\",\"Loading to Sampler\":\"正在載入取樣器\",\"正在加载到采样器\":\"正在載入取樣器\",\"正在載入取樣器\":\"正在載入取樣器\",\"Cargando en el sampler\":\"正在載入取樣器\",\"Loading..\":\"載入中…\",\"加载中…\":\"載入中…\",\"載入中…\":\"載入中…\",\"Local Drive\":\"本機磁碟\",\"本地磁盘\":\"本機磁碟\",\"本機磁碟\":\"本機磁碟\",\"Unidad local\":\"本機磁碟\",\"Lock\":\"鎖定\",\"Bloquear\":\"鎖定\",\"Locked\":\"已鎖定\",\"已锁定\":\"已鎖定\",\"已鎖定\":\"已鎖定\",\"Bloqueado\":\"已鎖定\",\"Login & Device Registration Successful\":\"登入並註冊裝置成功\",\"登录并注册设备成功\":\"登入並註冊裝置成功\",\"登入並註冊裝置成功\":\"登入並註冊裝置成功\",\"Inicio de sesión y registro del dispositivo correctos\":\"登入並註冊裝置成功\",\"Login Successful\":\"登入成功\",\"登录成功\":\"登入成功\",\"登入成功\":\"登入成功\",\"Inicio de sesión correcto\":\"登入成功\",\"Match Rules\":\"Match 規則\",\"Match 规则\":\"Match 規則\",\"Match 規則\":\"Match 規則\",\"Reglas de Match\":\"Match 規則\",\"Maximizing Recording Volume\":\"正在最佳化錄音音量\",\"正在优化录音音量\":\"正在最佳化錄音音量\",\"正在最佳化錄音音量\":\"正在最佳化錄音音量\",\"Maximizando el volumen de grabación\":\"正在最佳化錄音音量\",\"Media not ejected properly. This can corrupt the database. Eject before removing.\":\"儲存裝置未正確退出，可能損壞資料庫。請先退出再拔除。\",\"存储设备未正确弹出，可能损坏数据库。请先弹出再拔出。\":\"儲存裝置未正確退出，可能損壞資料庫。請先退出再拔除。\",\"儲存裝置未正確退出，可能損壞資料庫。請先退出再拔除。\":\"儲存裝置未正確退出，可能損壞資料庫。請先退出再拔除。\",\"El soporte no se expulsó correctamente. Esto puede dañar la base de datos. Expúlsalo antes de retirarlo.\":\"儲存裝置未正確退出，可能損壞資料庫。請先退出再拔除。\",\"New UI\":\"新介面\",\"新界面\":\"新介面\",\"新介面\":\"新介面\",\"Nueva interfaz\":\"新介面\",\"No Accounts Found\":\"找不到帳號\",\"未找到账号\":\"找不到帳號\",\"找不到帳號\":\"找不到帳號\",\"No se encontraron cuentas\":\"找不到帳號\",\"No Update Available\":\"沒有可用更新\",\"No hay actualizaciones\":\"沒有可用更新\",\"No source drive available\":\"沒有可用的來源磁碟\",\"没有可用的来源盘\":\"沒有可用的來源磁碟\",\"沒有可用的來源磁碟\":\"沒有可用的來源磁碟\",\"No hay unidad de origen\":\"沒有可用的來源磁碟\",\"Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.\":\"節拍網格、Cue、Loop 和波形資料不會被儲存，也不會顯示已播放狀態。要啟用這些功能，請連接相容的儲存裝置。\",\"节拍网格、Cue、Loop 和波形数据不会被保存，也不会显示已播放状态。要启用这些功能，请连接兼容的存储设备。\":\"節拍網格、Cue、Loop 和波形資料不會被儲存，也不會顯示已播放狀態。要啟用這些功能，請連接相容的儲存裝置。\",\"節拍網格、Cue、Loop 和波形資料不會被儲存，也不會顯示已播放狀態。要啟用這些功能，請連接相容的儲存裝置。\":\"節拍網格、Cue、Loop 和波形資料不會被儲存，也不會顯示已播放狀態。要啟用這些功能，請連接相容的儲存裝置。\",\"Los datos de beatgrid, cue, loop y forma de onda no se guardarán y no se mostrará el estado de reproducido. Para activar estas funciones, conecta una unidad compatible.\":\"節拍網格、Cue、Loop 和波形資料不會被儲存，也不會顯示已播放狀態。要啟用這些功能，請連接相容的儲存裝置。\",\"Note: Existing streaming/cloud logins will be removed and tracks loaded to deck will be ejected.\":\"注意：現有的串流/雲端登入將被移除，已載入碟機的曲目將被退出。\",\"注意：现有的流媒体/云端登录将被移除，已加载到碟机的曲目将被退出。\":\"注意：現有的串流/雲端登入將被移除，已載入碟機的曲目將被退出。\",\"注意：現有的串流/雲端登入將被移除，已載入碟機的曲目將被退出。\":\"注意：現有的串流/雲端登入將被移除，已載入碟機的曲目將被退出。\",\"Nota: se eliminarán los inicios de sesión de streaming/nube y se expulsarán las pistas cargadas en los decks.\":\"注意：現有的串流/雲端登入將被移除，已載入碟機的曲目將被退出。\",\"OK\":\"確定\",\"Offline Device Limit Reached\":\"已達離線裝置上限\",\"已达到离线设备上限\":\"已達離線裝置上限\",\"已達離線裝置上限\":\"已達離線裝置上限\",\"Límite offline alcanzado\":\"已達離線裝置上限\",\"Offline Library Management\":\"離線曲庫管理\",\"离线曲库管理\":\"離線曲庫管理\",\"離線曲庫管理\":\"離線曲庫管理\",\"Gestión de la biblioteca sin conexión\":\"離線曲庫管理\",\"Offline Track Total\":\"離線曲目總數\",\"离线曲目总数\":\"離線曲目總數\",\"離線曲目總數\":\"離線曲目總數\",\"Total de pistas sin conexión\":\"離線曲目總數\",\"Or visit\":\"或造訪\",\"或访问\":\"或造訪\",\"或造訪\":\"或造訪\",\"O visita\":\"或造訪\",\"Or visit \":\"或造訪 \",\"或访问 \":\"或造訪 \",\"或造訪 \":\"或造訪 \",\"O visita \":\"或造訪 \",\"PLAYER\":\"碟機\",\"REPRODUCTOR\":\"碟機\",\"PLAYER %1\":\"碟機 %1\",\"碟机 %1\":\"碟機 %1\",\"碟機 %1\":\"碟機 %1\",\"REPRODUCTOR %1\":\"碟機 %1\",\"POWER LOSS\":\"斷電\",\"断电\":\"斷電\",\"斷電\":\"斷電\",\"CORTE DE CORRIENTE\":\"斷電\",\"Pause playback to enable\":\"暫停播放後可用\",\"暂停播放后可用\":\"暫停播放後可用\",\"暫停播放後可用\":\"暫停播放後可用\",\"Pausa la reproducción para activarlo\":\"暫停播放後可用\",\"Playback was stopped due to 5 consecutive errors. Please check your connection.\":\"連續 5 次出錯，播放已停止。請檢查網路連線。\",\"连续 5 次出错，播放已停止。请检查网络连接。\":\"連續 5 次出錯，播放已停止。請檢查網路連線。\",\"連續 5 次出錯，播放已停止。請檢查網路連線。\":\"連續 5 次出錯，播放已停止。請檢查網路連線。\",\"La reproducción se detuvo tras 5 errores seguidos. Comprueba tu conexión.\":\"連續 5 次出錯，播放已停止。請檢查網路連線。\",\"Players must be set to the same streaming quality to instant double.\":\"碟機需設為相同的串流音質才能 Instant Double。\",\"碟机需设为相同的流媒体音质才能 Instant Double。\":\"碟機需設為相同的串流音質才能 Instant Double。\",\"碟機需設為相同的串流音質才能 Instant Double。\":\"碟機需設為相同的串流音質才能 Instant Double。\",\"Los reproductores deben tener la misma calidad de streaming para usar Instant Double.\":\"碟機需設為相同的串流音質才能 Instant Double。\",\"Playlist Bank could not be assigned.\":\"無法指派 Playlist Bank。\",\"无法分配 Playlist Bank。\":\"無法指派 Playlist Bank。\",\"無法指派 Playlist Bank。\":\"無法指派 Playlist Bank。\",\"No se pudo asignar el Playlist Bank.\":\"無法指派 Playlist Bank。\",\"Playlist deck cannot be enabled as recording is in process.\":\"正在錄音，無法啟用歌單碟機。\",\"正在录音，无法启用歌单碟机。\":\"正在錄音，無法啟用歌單碟機。\",\"正在錄音，無法啟用歌單碟機。\":\"正在錄音，無法啟用歌單碟機。\",\"El Playlist Deck no se puede activar mientras se está grabando.\":\"正在錄音，無法啟用歌單碟機。\",\"Please ensure your internal drive has been formatted to exFAT\":\"請確認內建硬碟已格式化為 exFAT\",\"请确认内置硬盘已格式化为 exFAT\":\"請確認內建硬碟已格式化為 exFAT\",\"請確認內建硬碟已格式化為 exFAT\":\"請確認內建硬碟已格式化為 exFAT\",\"Asegúrate de que la unidad interna esté formateada en exFAT\":\"請確認內建硬碟已格式化為 exFAT\",\"Please reboot to activate.\":\"請重新啟動以啟用。\",\"请重启以启用。\":\"請重新啟動以啟用。\",\"請重新啟動以啟用。\":\"請重新啟動以啟用。\",\"Reinicia para activarlo.\":\"請重新啟動以啟用。\",\"Please shutdown device\":\"請關閉裝置\",\"请关闭设备\":\"請關閉裝置\",\"請關閉裝置\":\"請關閉裝置\",\"Apaga el dispositivo\":\"請關閉裝置\",\"Recording error\":\"錄音錯誤\",\"录音出错\":\"錄音錯誤\",\"錄音錯誤\":\"錄音錯誤\",\"Error de grabación\":\"錄音錯誤\",\"Release\":\"發行\",\"发行\":\"發行\",\"發行\":\"發行\",\"Lanzamiento\":\"發行\",\"Remove All Tracks\":\"移除全部曲目\",\"移除全部曲目\":\"移除全部曲目\",\"Quitar todas las pistas\":\"移除全部曲目\",\"Remove Offline Tracks\":\"移除離線曲目\",\"移除离线曲目\":\"移除離線曲目\",\"移除離線曲目\":\"移除離線曲目\",\"Quitar pistas sin conexión\":\"移除離線曲目\",\"Retry\":\"重試\",\"重试\":\"重試\",\"重試\":\"重試\",\"Reintentar\":\"重試\",\"SAVE TO MY DRIVE\":\"儲存到我的磁碟\",\"保存到我的盘\":\"儲存到我的磁碟\",\"儲存到我的磁碟\":\"儲存到我的磁碟\",\"GUARDAR EN MI UNIDAD\":\"儲存到我的磁碟\",\"SEARCH\":\"搜尋\",\"BUSCAR\":\"搜尋\",\"SEARCHING\":\"搜尋中\",\"搜索中\":\"搜尋中\",\"搜尋中\":\"搜尋中\",\"BUSCANDO\":\"搜尋中\",\"UPDATING\":\"更新中\",\"更新中\":\"更新中\",\"ACTUALIZANDO\":\"更新中\",\"Save as...\":\"另存為…\",\"另存为…\":\"另存為…\",\"另存為…\":\"另存為…\",\"Guardar como…\":\"另存為…\",\"Select a Crate or Playlist in browse view and assign it to this playlist deck.\":\"在瀏覽介面選擇一個 Crate 或歌單，並指派給這個歌單碟機。\",\"在浏览界面选择一个 Crate 或歌单，并分配给这个歌单碟机。\":\"在瀏覽介面選擇一個 Crate 或歌單，並指派給這個歌單碟機。\",\"在瀏覽介面選擇一個 Crate 或歌單，並指派給這個歌單碟機。\":\"在瀏覽介面選擇一個 Crate 或歌單，並指派給這個歌單碟機。\",\"Elige un Crate o una lista en el explorador y asígnalo a este Playlist Deck.\":\"在瀏覽介面選擇一個 Crate 或歌單，並指派給這個歌單碟機。\",\"Select device to collect saved recordings\":\"選擇儲存錄音的裝置\",\"选择保存录音的设备\":\"選擇儲存錄音的裝置\",\"選擇儲存錄音的裝置\":\"選擇儲存錄音的裝置\",\"Elige el dispositivo donde guardar las grabaciones\":\"選擇儲存錄音的裝置\",\"Shift Left\":\"左移\",\"左移\":\"左移\",\"Desplazar a la izquierda\":\"左移\",\"Shift Right\":\"右移\",\"右移\":\"右移\",\"Desplazar a la derecha\":\"右移\",\"Skip profile login\":\"略過帳號登入\",\"跳过账号登录\":\"略過帳號登入\",\"略過帳號登入\":\"略過帳號登入\",\"Omitir inicio de sesión del perfil\":\"略過帳號登入\",\"Storage Used\":\"已用空間\",\"已用空间\":\"已用空間\",\"已用空間\":\"已用空間\",\"Almacenamiento usado\":\"已用空間\",\"Stream Limit Reached\":\"已達同時播放上限\",\"已达到同时播放上限\":\"已達同時播放上限\",\"已達同時播放上限\":\"已達同時播放上限\",\"Límite de streams alcanzado\":\"已達同時播放上限\",\"Streaming quality mismatch\":\"串流音質不一致\",\"流媒体音质不一致\":\"串流音質不一致\",\"串流音質不一致\":\"串流音質不一致\",\"Calidad de streaming distinta\":\"串流音質不一致\",\"Subscription level insufficient.\":\"訂閱等級不足。\",\"订阅等级不足。\":\"訂閱等級不足。\",\"訂閱等級不足。\":\"訂閱等級不足。\",\"Nivel de suscripción insuficiente.\":\"訂閱等級不足。\",\"Tap Tempo\":\"手動打拍測速\",\"手动打拍测速\":\"手動打拍測速\",\"手動打拍測速\":\"手動打拍測速\",\"The following peripherals did not come online during boot\":\"以下周邊裝置在開機時未上線\",\"以下外设在启动时未上线\":\"以下周邊裝置在開機時未上線\",\"以下周邊裝置在開機時未上線\":\"以下周邊裝置在開機時未上線\",\"Los siguientes periféricos no se conectaron durante el arranque\":\"以下周邊裝置在開機時未上線\",\"The following track is too long and can not be downloaded.\":\"以下曲目過長，無法下載。\",\"以下曲目过长，无法下载。\":\"以下曲目過長，無法下載。\",\"以下曲目過長，無法下載。\":\"以下曲目過長，無法下載。\",\"La siguiente pista es demasiado larga y no se puede descargar.\":\"以下曲目過長，無法下載。\",\"The pairing process may require a short wait time after approval.\":\"核准後配對可能需要稍等片刻。\",\"批准后配对可能需要稍等片刻。\":\"核准後配對可能需要稍等片刻。\",\"核准後配對可能需要稍等片刻。\":\"核准後配對可能需要稍等片刻。\",\"El emparejamiento puede tardar un poco tras la aprobación.\":\"核准後配對可能需要稍等片刻。\",\"The track length for the selected quality is too long.\":\"所選音質下曲目長度過長。\",\"所选音质下曲目时长过长。\":\"所選音質下曲目長度過長。\",\"所選音質下曲目長度過長。\":\"所選音質下曲目長度過長。\",\"La pista es demasiado larga para la calidad seleccionada.\":\"所選音質下曲目長度過長。\",\"This type of list or source is not supported for use with Playlist Bank.\":\"Playlist Bank 不支援此類清單或來源。\",\"Playlist Bank 不支持此类列表或来源。\":\"Playlist Bank 不支援此類清單或來源。\",\"Playlist Bank 不支援此類清單或來源。\":\"Playlist Bank 不支援此類清單或來源。\",\"Este tipo de lista u origen no se puede usar con Playlist Bank.\":\"Playlist Bank 不支援此類清單或來源。\",\"To reduce search time, please select only fields in which you wish to search.\":\"為縮短搜尋時間，請只勾選需要搜尋的欄位。\",\"为缩短搜索时间，请只勾选需要搜索的字段。\":\"為縮短搜尋時間，請只勾選需要搜尋的欄位。\",\"為縮短搜尋時間，請只勾選需要搜尋的欄位。\":\"為縮短搜尋時間，請只勾選需要搜尋的欄位。\",\"Para buscar más rápido, elige solo los campos en los que quieras buscar.\":\"為縮短搜尋時間，請只勾選需要搜尋的欄位。\",\"To start playback, press play on deck.\":\"按碟機上的播放鍵開始播放。\",\"按碟机上的播放键开始播放。\":\"按碟機上的播放鍵開始播放。\",\"按碟機上的播放鍵開始播放。\":\"按碟機上的播放鍵開始播放。\",\"Para empezar, pulsa play en el deck.\":\"按碟機上的播放鍵開始播放。\",\"Touch and hold the Engine DJ logo to turn on\":\"長按 Engine DJ 標誌開機\",\"长按 Engine DJ 标志开机\":\"長按 Engine DJ 標誌開機\",\"長按 Engine DJ 標誌開機\":\"長按 Engine DJ 標誌開機\",\"Mantén pulsado el logo de Engine DJ para encender\":\"長按 Engine DJ 標誌開機\",\"Track Too Long\":\"曲目過長\",\"曲目过长\":\"曲目過長\",\"曲目過長\":\"曲目過長\",\"Pista demasiado larga\":\"曲目過長\",\"Tracks may be hidden by Match\":\"部分曲目可能被 Match 隱藏\",\"部分曲目可能被 Match 隐藏\":\"部分曲目可能被 Match 隱藏\",\"部分曲目可能被 Match 隱藏\":\"部分曲目可能被 Match 隱藏\",\"Match puede estar ocultando pistas\":\"部分曲目可能被 Match 隱藏\",\"Update To Latest Database\":\"更新到最新資料庫\",\"更新到最新数据库\":\"更新到最新資料庫\",\"更新到最新資料庫\":\"更新到最新資料庫\",\"Actualizar a la última base de datos\":\"更新到最新資料庫\",\"Using a web browser on your mobile device or computer, please go to:\":\"請在手機或電腦的瀏覽器中開啟：\",\"请在手机或电脑的浏览器中打开：\":\"請在手機或電腦的瀏覽器中開啟：\",\"請在手機或電腦的瀏覽器中開啟：\":\"請在手機或電腦的瀏覽器中開啟：\",\"Desde el navegador de tu móvil u ordenador, ve a:\":\"請在手機或電腦的瀏覽器中開啟：\",\"Visit\":\"造訪\",\"访问\":\"造訪\",\"造訪\":\"造訪\",\"Visita\":\"造訪\",\"WAITING FOR \":\"等待 \",\"等待 \":\"等待 \",\"ESPERANDO A \":\"等待 \",\"Warning\":\"警告\",\"警告\":\"警告\",\"Aviso\":\"警告\",\"Welcome to Engine DJ\":\"歡迎使用 Engine DJ\",\"欢迎使用 Engine DJ\":\"歡迎使用 Engine DJ\",\"歡迎使用 Engine DJ\":\"歡迎使用 Engine DJ\",\"Te damos la bienvenida a Engine DJ\":\"歡迎使用 Engine DJ\",\"Would you like to stop the current download to load this new track?\":\"要停止目前下載並載入這首新曲目嗎？\",\"要停止当前下载并加载这首新曲目吗？\":\"要停止目前下載並載入這首新曲目嗎？\",\"要停止目前下載並載入這首新曲目嗎？\":\"要停止目前下載並載入這首新曲目嗎？\",\"¿Quieres detener la descarga actual para cargar esta pista nueva?\":\"要停止目前下載並載入這首新曲目嗎？\",\"Your recording was saved to the destination\":\"錄音已儲存到目標位置\",\"录音已保存到目标位置\":\"錄音已儲存到目標位置\",\"錄音已儲存到目標位置\":\"錄音已儲存到目標位置\",\"Tu grabación se ha guardado en el destino\":\"錄音已儲存到目標位置\",\"and use the code below to activate this device.\":\"並輸入下方的代碼啟用這台裝置。\",\"并输入下面的代码激活这台设备。\":\"並輸入下方的代碼啟用這台裝置。\",\"並輸入下方的代碼啟用這台裝置。\":\"並輸入下方的代碼啟用這台裝置。\",\"e introduce el código de abajo para activar este dispositivo.\":\"並輸入下方的代碼啟用這台裝置。\",\"High-speed SD card\":\"高速 SD 卡模式\",\"高速 SD 卡模式\":\"高速 SD 卡模式\",\"Tarjeta SD de alta velocidad\":\"高速 SD 卡模式\",\"Experimental: faster SD card reading (about 2x). Turn off if the SD card is not recognised.\":\"實驗性：加快 SD 卡讀取速度（約 2 倍）。若無法辨識 SD 卡請關閉。\",\"实验性：加快 SD 卡读取速度（约 2 倍）。若无法识别 SD 卡请关闭。\":\"實驗性：加快 SD 卡讀取速度（約 2 倍）。若無法辨識 SD 卡請關閉。\",\"實驗性：加快 SD 卡讀取速度（約 2 倍）。若無法辨識 SD 卡請關閉。\":\"實驗性：加快 SD 卡讀取速度（約 2 倍）。若無法辨識 SD 卡請關閉。\",\"Experimental: lectura más rápida de tarjetas SD (aprox. 2x). Desactívalo si no se reconoce la tarjeta SD.\":\"實驗性：加快 SD 卡讀取速度（約 2 倍）。若無法辨識 SD 卡請關閉。\",\"Applies at next start or SD insert\":\"將在下次啟動或重新插入 SD 卡時生效\",\"将在下次启动或重新插入 SD 卡时生效\":\"將在下次啟動或重新插入 SD 卡時生效\",\"將在下次啟動或重新插入 SD 卡時生效\":\"將在下次啟動或重新插入 SD 卡時生效\",\"Se aplicará al próximo inicio o al insertar la tarjeta SD\":\"將在下次啟動或重新插入 SD 卡時生效\",\"Remote access\":\"遠端存取\",\"远程访问\":\"遠端存取\",\"遠端存取\":\"遠端存取\",\"Acceso remoto\":\"遠端存取\",\"Scan to open the console\":\"掃碼開啟控制台\",\"扫码打开控制台\":\"掃碼開啟控制台\",\"掃碼開啟控制台\":\"掃碼開啟控制台\",\"Escanea para abrir la consola\":\"掃碼開啟控制台\",\"Scan the QR code at the bottom of About / Update to open the console\":\"可在「關於 / 更新」最下方掃碼進入控制台\",\"可在「关于 / 更新」最下方扫码进入控制台\":\"可在「關於 / 更新」最下方掃碼進入控制台\",\"可在「關於 / 更新」最下方掃碼進入控制台\":\"可在「關於 / 更新」最下方掃碼進入控制台\",\"Escanea el código QR al final de Acerca de / Actualizar para abrir la consola\":\"可在「關於 / 更新」最下方掃碼進入控制台\",\"Starting…\":\"正在啟動…\",\"正在启动…\":\"正在啟動…\",\"正在啟動…\":\"正在啟動…\",\"Iniciando…\":\"正在啟動…\",\"Error\":\"錯誤\",\"错误\":\"錯誤\",\"錯誤\":\"錯誤\"}", "es": "{\"24 Hour Clock\":\"Reloj de 24 horas\",\"24 小时制\":\"Reloj de 24 horas\",\"24 小時制\":\"Reloj de 24 horas\",\"Reloj de 24 horas\":\"Reloj de 24 horas\",\"4-Deck Waveform\":\"Forma de onda de 4 decks\",\"四轨波形显示\":\"Forma de onda de 4 decks\",\"四軌波形顯示\":\"Forma de onda de 4 decks\",\"Forma de onda de 4 decks\":\"Forma de onda de 4 decks\",\"About / Update\":\"Acerca de / Actualizar\",\"关于 / 更新\":\"Acerca de / Actualizar\",\"關於 / 更新\":\"Acerca de / Actualizar\",\"Acerca de / Actualizar\":\"Acerca de / Actualizar\",\"Account\":\"Cuenta\",\"账号\":\"Cuenta\",\"帳號\":\"Cuenta\",\"Cuenta\":\"Cuenta\",\"Added\":\"Añadido\",\"添加日期\":\"Añadido\",\"新增日期\":\"Añadido\",\"Añadido\":\"Añadido\",\"Album\":\"Álbum\",\"专辑\":\"Álbum\",\"專輯\":\"Álbum\",\"Álbum\":\"Álbum\",\"Are you sure you want to log out of your Engine DJ Profile?\":\"¿Seguro que deseas cerrar sesión de tu perfil Engine DJ?\",\"确定要退出 Engine DJ 账号吗？\":\"¿Seguro que deseas cerrar sesión de tu perfil Engine DJ?\",\"確定要登出 Engine DJ 帳號嗎？\":\"¿Seguro que deseas cerrar sesión de tu perfil Engine DJ?\",\"¿Seguro que deseas cerrar sesión de tu perfil Engine DJ?\":\"¿Seguro que deseas cerrar sesión de tu perfil Engine DJ?\",\"Assign Input to\":\"Asignar entrada a\",\"输入分配到\":\"Asignar entrada a\",\"輸入分配到\":\"Asignar entrada a\",\"Asignar entrada a\":\"Asignar entrada a\",\"Attenuation\":\"Atenuación\",\"衰减\":\"Atenuación\",\"衰減\":\"Atenuación\",\"Atenuación\":\"Atenuación\",\"Auto Connect\":\"Conexión automática\",\"自动连接\":\"Conexión automática\",\"自動連線\":\"Conexión automática\",\"Conexión automática\":\"Conexión automática\",\"Bass\":\"Graves\",\"低音\":\"Graves\",\"Graves\":\"Graves\",\"Battery Charging\":\"Cargando batería\",\"电池充电中\":\"Cargando batería\",\"電池充電中\":\"Cargando batería\",\"Cargando batería\":\"Cargando batería\",\"Battery Power\":\"Alimentación por batería\",\"电池供电\":\"Alimentación por batería\",\"電池供電\":\"Alimentación por batería\",\"Alimentación por batería\":\"Alimentación por batería\",\"Battery level is low\":\"Nivel de batería bajo\",\"电池电量低\":\"Nivel de batería bajo\",\"電池電量低\":\"Nivel de batería bajo\",\"Nivel de batería bajo\":\"Nivel de batería bajo\",\"Beat Grid Edit\":\"Editar Beat Grid\",\"节拍网格编辑\":\"Editar Beat Grid\",\"節拍網格編輯\":\"Editar Beat Grid\",\"Editar Beat Grid\":\"Editar Beat Grid\",\"Bluetooth\":\"Bluetooth\",\"蓝牙\":\"Bluetooth\",\"藍牙\":\"Bluetooth\",\"Bluetooth Device Volume\":\"Volumen Bluetooth\",\"蓝牙设备音量\":\"Volumen Bluetooth\",\"藍牙裝置音量\":\"Volumen Bluetooth\",\"Volumen Bluetooth\":\"Volumen Bluetooth\",\"BPM Decimals\":\"Decimales de BPM\",\"BPM 小数位数\":\"Decimales de BPM\",\"BPM 小數位數\":\"Decimales de BPM\",\"Decimales de BPM\":\"Decimales de BPM\",\"BPM Filter Tolerance\":\"Tolerancia de filtro BPM\",\"BPM 筛选容差\":\"Tolerancia de filtro BPM\",\"BPM 篩選容差\":\"Tolerancia de filtro BPM\",\"Tolerancia de filtro BPM\":\"Tolerancia de filtro BPM\",\"BPM Range\":\"Rango de BPM\",\"BPM 范围\":\"Rango de BPM\",\"BPM 範圍\":\"Rango de BPM\",\"Rango de BPM\":\"Rango de BPM\",\"CANCEL\":\"CANCELAR\",\"取消\":\"Cancelar\",\"CANCELAR\":\"CANCELAR\",\"CLEAR\":\"BORRAR\",\"清除\":\"BORRAR\",\"BORRAR\":\"BORRAR\",\"CLOSE\":\"CERRAR\",\"关闭\":\"Descartar\",\"關閉\":\"Descartar\",\"CERRAR\":\"CERRAR\",\"Calibrate\":\"Calibrar\",\"校准\":\"Calibrar\",\"校準\":\"Calibrar\",\"Calibrar\":\"Calibrar\",\"Calibrate Crossfader\":\"Calibrar crossfader\",\"校准交叉推子\":\"Calibrar crossfader\",\"校準交叉推桿\":\"Calibrar crossfader\",\"Calibrar crossfader\":\"Calibrar crossfader\",\"Calibrating platter touch sensitivity\":\"Calibrando sensibilidad táctil del plato\",\"正在校准转盘触摸灵敏度\":\"Calibrando sensibilidad táctil del plato\",\"正在校準轉盤觸控靈敏度\":\"Calibrando sensibilidad táctil del plato\",\"Calibrando sensibilidad táctil del plato\":\"Calibrando sensibilidad táctil del plato\",\"Cancel\":\"Cancelar\",\"Cancelar\":\"Cancelar\",\"Change Storage Device\":\"Cambiar dispositivo de almacenamiento\",\"更换存储设备\":\"Cambiar dispositivo de almacenamiento\",\"更換儲存裝置\":\"Cambiar dispositivo de almacenamiento\",\"Cambiar dispositivo de almacenamiento\":\"Cambiar dispositivo de almacenamiento\",\"Clear Database\":\"Borrar base de datos\",\"清空数据库\":\"Borrar base de datos\",\"清空資料庫\":\"Borrar base de datos\",\"Borrar base de datos\":\"Borrar base de datos\",\"Clear Prepare list?\":\"¿Borrar lista de preparación?\",\"清空准备列表？\":\"¿Borrar lista de preparación?\",\"清空準備清單？\":\"¿Borrar lista de preparación?\",\"¿Borrar lista de preparación?\":\"¿Borrar lista de preparación?\",\"Clear Waveform/Cue/Loop data\":\"Borrar datos de forma de onda/Cue/Loop\",\"清除波形/Cue/Loop 数据\":\"Borrar datos de forma de onda/Cue/Loop\",\"清除波形/Cue/Loop 資料\":\"Borrar datos de forma de onda/Cue/Loop\",\"Borrar datos de forma de onda/Cue/Loop\":\"Borrar datos de forma de onda/Cue/Loop\",\"Close\":\"Cerrar\",\"Cerrar\":\"Cerrar\",\"Cloud\":\"Nube\",\"云端\":\"Nube\",\"雲端\":\"Nube\",\"Nube\":\"Nube\",\"Collection\":\"Colección\",\"曲库\":\"BIBLIOTECA\",\"曲庫\":\"BIBLIOTECA\",\"Colección\":\"Colección\",\"Comment\":\"Comentario\",\"备注\":\"Comentario\",\"備註\":\"Comentario\",\"Comentario\":\"Comentario\",\"Computer Mode\":\"Modo ordenador\",\"电脑模式\":\"Modo ordenador\",\"電腦模式\":\"Modo ordenador\",\"Modo ordenador\":\"Modo ordenador\",\"Confirm\":\"Confirmar\",\"确认\":\"Confirmar\",\"確認\":\"Confirmar\",\"Confirmar\":\"Confirmar\",\"Connect New Sources\":\"Conectar nuevas fuentes\",\"连接新来源\":\"Conectar nuevas fuentes\",\"連接新來源\":\"Conectar nuevas fuentes\",\"Conectar nuevas fuentes\":\"Conectar nuevas fuentes\",\"Connection\":\"Conexión\",\"连接\":\"Conexión\",\"連線\":\"Conexión\",\"Conexión\":\"Conexión\",\"Continue\":\"Continuar\",\"连续播放\":\"Continuar\",\"連續播放\":\"Continuar\",\"Continuar\":\"Continuar\",\"Cue Solo Mode\":\"Modo Cue Solo\",\"Cue 独听模式\":\"Modo Cue Solo\",\"Cue 獨聽模式\":\"Modo Cue Solo\",\"Modo Cue Solo\":\"Modo Cue Solo\",\"Current\":\"Actual\",\"当前\":\"Actual\",\"目前\":\"Actual\",\"Actual\":\"Actual\",\"Database is up to date.\":\"La base de datos está actualizada.\",\"数据库已是最新。\":\"La base de datos está actualizada.\",\"資料庫已是最新。\":\"La base de datos está actualizada.\",\"La base de datos está actualizada.\":\"La base de datos está actualizada.\",\"Database not found.\":\"Base de datos no encontrada.\",\"未找到数据库。\":\"Base de datos no encontrada.\",\"找不到資料庫。\":\"Base de datos no encontrada.\",\"Base de datos no encontrada.\":\"Base de datos no encontrada.\",\"Date\":\"Fecha\",\"日期\":\"Fecha\",\"Fecha\":\"Fecha\",\"Day Mode\":\"Modo día\",\"日间模式\":\"Modo día\",\"日間模式\":\"Modo día\",\"Modo día\":\"Modo día\",\"Decks\":\"Decks\",\"碟机\":\"REPRODUCTOR\",\"碟機\":\"REPRODUCTOR\",\"Decrease BPM\":\"Disminuir BPM\",\"降低 BPM\":\"Disminuir BPM\",\"Disminuir BPM\":\"Disminuir BPM\",\"Default Beat Jump Size\":\"Tamaño de beat jump inicial\",\"默认节拍跳跃长度\":\"Tamaño de beat jump inicial\",\"預設節拍跳躍長度\":\"Tamaño de beat jump inicial\",\"Tamaño de beat jump inicial\":\"Tamaño de beat jump inicial\",\"Default Loop Size\":\"Tamaño de loop inicial\",\"默认 Loop 长度\":\"Tamaño de loop inicial\",\"預設 Loop 長度\":\"Tamaño de loop inicial\",\"Tamaño de loop inicial\":\"Tamaño de loop inicial\",\"Default Scratch Mode\":\"Modo scratch predeterminado\",\"默认搓碟模式\":\"Modo scratch predeterminado\",\"預設刷碟模式\":\"Modo scratch predeterminado\",\"Modo scratch predeterminado\":\"Modo scratch predeterminado\",\"Default Speed Range\":\"Rango de velocidad predeterminado\",\"默认变速范围\":\"Rango de velocidad predeterminado\",\"預設變速範圍\":\"Rango de velocidad predeterminado\",\"Rango de velocidad predeterminado\":\"Rango de velocidad predeterminado\",\"Device\":\"Dispositivo\",\"设备\":\"Dispositivos\",\"裝置\":\"Dispositivos\",\"Dispositivo\":\"Dispositivo\",\"Device Storage\":\"Almacenamiento del dispositivo\",\"设备存储\":\"Almacenamiento del dispositivo\",\"裝置儲存\":\"Almacenamiento del dispositivo\",\"Almacenamiento del dispositivo\":\"Almacenamiento del dispositivo\",\"Devices\":\"Dispositivos\",\"Dispositivos\":\"Dispositivos\",\"Display Album Art\":\"Mostrar carátula\",\"显示专辑封面\":\"Mostrar carátula\",\"顯示專輯封面\":\"Mostrar carátula\",\"Mostrar carátula\":\"Mostrar carátula\",\"Done\":\"Hecho\",\"完成\":\"HECHO\",\"Hecho\":\"Hecho\",\"DONE\":\"HECHO\",\"HECHO\":\"HECHO\",\"Double BPM\":\"Doble de BPM\",\"BPM 翻倍\":\"Doble de BPM\",\"BPM 加倍\":\"Doble de BPM\",\"Doble de BPM\":\"Doble de BPM\",\"Download in progress\":\"Descarga en curso\",\"正在下载\":\"Descargando\",\"正在下載\":\"Descargando\",\"Descarga en curso\":\"Descarga en curso\",\"Download Interrupted\":\"Descarga interrumpida\",\"下载已中断\":\"Descarga interrumpida\",\"下載已中斷\":\"Descarga interrumpida\",\"Descarga interrumpida\":\"Descarga interrumpida\",\"Eject\":\"Expulsar\",\"弹出\":\"Expulsar\",\"退出\":\"Expulsar\",\"Expulsar\":\"Expulsar\",\"Eject anyway\":\"Expulsar de todos modos\",\"仍然弹出\":\"Expulsar de todos modos\",\"仍然退出\":\"Expulsar de todos modos\",\"Expulsar de todos modos\":\"Expulsar de todos modos\",\"Eject track\":\"Expulsar pista\",\"卸载曲目\":\"Expulsar pista\",\"卸載曲目\":\"Expulsar pista\",\"Expulsar pista\":\"Expulsar pista\",\"Enabled\":\"Habilitado\",\"已启用\":\"Habilitado\",\"已啟用\":\"Habilitado\",\"Habilitado\":\"Habilitado\",\"Encoder Behavior\":\"Comportamiento del selector\",\"旋钮行为\":\"Comportamiento del selector\",\"旋鈕行為\":\"Comportamiento del selector\",\"Comportamiento del selector\":\"Comportamiento del selector\",\"Engine Lighting\":\"Iluminación Engine\",\"Engine 灯光\":\"Iluminación Engine\",\"Engine 燈光\":\"Iluminación Engine\",\"Iluminación Engine\":\"Iluminación Engine\",\"Factory Reset\":\"Restablecer a fábrica\",\"恢复出厂设置\":\"Restablecer a fábrica\",\"恢復原廠設定\":\"Restablecer a fábrica\",\"Restablecer a fábrica\":\"Restablecer a fábrica\",\"Failed to load track\":\"Error al cargar la pista\",\"曲目加载失败\":\"Error al cargar la pista\",\"曲目載入失敗\":\"Error al cargar la pista\",\"Error al cargar la pista\":\"Error al cargar la pista\",\"Features\":\"Funciones\",\"功能\":\"Funciones\",\"Funciones\":\"Funciones\",\"Fetching more content..\":\"Cargando más contenido…\",\"正在加载更多内容…\":\"Cargando más contenido…\",\"正在載入更多內容…\":\"Cargando más contenido…\",\"Cargando más contenido…\":\"Cargando más contenido…\",\"Fetching more tracks...\":\"Cargando más pistas…\",\"正在加载更多曲目…\":\"Cargando más pistas…\",\"正在載入更多曲目…\":\"Cargando más pistas…\",\"Cargando más pistas…\":\"Cargando más pistas…\",\"Fetching...\":\"Cargando…\",\"正在加载…\":\"Cargando…\",\"正在載入…\":\"Cargando…\",\"Cargando…\":\"Cargando…\",\"File Type\":\"Tipo de archivo\",\"文件类型\":\"Tipo de archivo\",\"檔案類型\":\"Tipo de archivo\",\"Tipo de archivo\":\"Tipo de archivo\",\"File unavailable.\":\"Archivo no disponible.\",\"文件不可用。\":\"Archivo no disponible.\",\"檔案無法使用。\":\"Archivo no disponible.\",\"Archivo no disponible.\":\"Archivo no disponible.\",\"Files\":\"Archivos\",\"文件\":\"Archivos\",\"檔案\":\"Archivos\",\"Archivos\":\"Archivos\",\"Filters\":\"Filtros\",\"筛选\":\"Filtros\",\"篩選\":\"Filtros\",\"Filtros\":\"Filtros\",\"Firmware Update Mode\":\"Modo de actualización de firmware\",\"固件更新模式\":\"Modo de actualización de firmware\",\"韌體更新模式\":\"Modo de actualización de firmware\",\"Modo de actualización de firmware\":\"Modo de actualización de firmware\",\"Folder\":\"Carpeta\",\"文件夹\":\"Carpeta\",\"資料夾\":\"Carpeta\",\"Carpeta\":\"Carpeta\",\"Force\":\"Forzar\",\"强制\":\"Forzar\",\"強制\":\"Forzar\",\"Forzar\":\"Forzar\",\"General Settings\":\"Ajustes generales\",\"常规设置\":\"Ajustes generales\",\"一般設定\":\"Ajustes generales\",\"Ajustes generales\":\"Ajustes generales\",\"Genre\":\"Género\",\"流派\":\"Género\",\"曲風\":\"Género\",\"Género\":\"Género\",\"Half BPM\":\"Mitad de BPM\",\"BPM 减半\":\"Mitad de BPM\",\"BPM 減半\":\"Mitad de BPM\",\"Mitad de BPM\":\"Mitad de BPM\",\"Headphone Gain\":\"Ganancia de auriculares\",\"耳机增益\":\"Ganancia de auriculares\",\"耳機增益\":\"Ganancia de auriculares\",\"Ganancia de auriculares\":\"Ganancia de auriculares\",\"Hide Played\":\"Ocultar reproducidas\",\"隐藏已播放\":\"Ocultar reproducidas\",\"隱藏已播放\":\"Ocultar reproducidas\",\"Ocultar reproducidas\":\"Ocultar reproducidas\",\"Hide Title/Artist\":\"Ocultar título/artista\",\"隐藏歌名/歌手\":\"Ocultar título/artista\",\"隱藏歌名/歌手\":\"Ocultar título/artista\",\"Ocultar título/artista\":\"Ocultar título/artista\",\"History\":\"Historial\",\"历史记录\":\"Historial\",\"歷史紀錄\":\"Historial\",\"Historial\":\"Historial\",\"Ignore\":\"Ignorar\",\"忽略\":\"Ignorar\",\"Ignorar\":\"Ignorar\",\"Import\":\"Importar\",\"导入\":\"Importar\",\"匯入\":\"Importar\",\"Importar\":\"Importar\",\"Increase BPM\":\"Aumentar BPM\",\"提高 BPM\":\"Aumentar BPM\",\"Aumentar BPM\":\"Aumentar BPM\",\"Info\":\"Info\",\"信息\":\"Info\",\"資訊\":\"Info\",\"Join\":\"Conectar\",\"加入\":\"Conectar\",\"Conectar\":\"Conectar\",\"Key\":\"Tonalidad\",\"调性\":\"Tonalidad\",\"調性\":\"Tonalidad\",\"Tonalidad\":\"Tonalidad\",\"Key Adjust\":\"Ajuste de tonalidad\",\"调性调整\":\"Ajuste de tonalidad\",\"調性調整\":\"Ajuste de tonalidad\",\"Ajuste de tonalidad\":\"Ajuste de tonalidad\",\"Key Filter\":\"Filtro de tonalidad\",\"调性筛选\":\"Filtro de tonalidad\",\"調性篩選\":\"Filtro de tonalidad\",\"Filtro de tonalidad\":\"Filtro de tonalidad\",\"Key Notation\":\"Notación de tonalidad\",\"调性记法\":\"Notación de tonalidad\",\"調性記法\":\"Notación de tonalidad\",\"Notación de tonalidad\":\"Notación de tonalidad\",\"Key Sync Mode\":\"Modo Key Sync\",\"调性同步模式\":\"Modo Key Sync\",\"調性同步模式\":\"Modo Key Sync\",\"Modo Key Sync\":\"Modo Key Sync\",\"LOG IN\":\"INICIAR SESIÓN\",\"登录\":\"Iniciar sesión\",\"登入\":\"Iniciar sesión\",\"INICIAR SESIÓN\":\"INICIAR SESIÓN\",\"LOG OUT\":\"CERRAR SESIÓN\",\"退出登录\":\"Cerrar sesión\",\"登出\":\"Cerrar sesión\",\"CERRAR SESIÓN\":\"CERRAR SESIÓN\",\"Label\":\"Sello\",\"厂牌\":\"Sello\",\"廠牌\":\"Sello\",\"Sello\":\"Sello\",\"Large\":\"Grande\",\"大\":\"Grande\",\"Grande\":\"Grande\",\"Legal\":\"Legal\",\"法律信息\":\"Legal\",\"法律資訊\":\"Legal\",\"Lighting\":\"Iluminación\",\"灯光\":\"Iluminación\",\"燈光\":\"Iluminación\",\"Iluminación\":\"Iluminación\",\"Live Stream\":\"Transmisión en directo\",\"直播推流\":\"Transmisión en directo\",\"Transmisión en directo\":\"Transmisión en directo\",\"Lock Playing Deck\":\"Bloquear deck en reproducción\",\"锁定播放中的碟机\":\"Bloquear deck en reproducción\",\"鎖定播放中的碟機\":\"Bloquear deck en reproducción\",\"Bloquear deck en reproducción\":\"Bloquear deck en reproducción\",\"Log In\":\"Iniciar sesión\",\"Iniciar sesión\":\"Iniciar sesión\",\"Logged Out\":\"Sesión cerrada\",\"已退出登录\":\"Sesión cerrada\",\"已登出\":\"Sesión cerrada\",\"Sesión cerrada\":\"Sesión cerrada\",\"Login Failed\":\"Error de inicio de sesión\",\"登录失败\":\"Error de inicio de sesión\",\"登入失敗\":\"Error de inicio de sesión\",\"Error de inicio de sesión\":\"Error de inicio de sesión\",\"Lost Connection\":\"Conexión perdida\",\"连接已断开\":\"Conexión perdida\",\"連線已中斷\":\"Conexión perdida\",\"Conexión perdida\":\"Conexión perdida\",\"Maintain Play State on Load\":\"Mantener estado de reproducción al cargar\",\"加载时保持播放状态\":\"Mantener estado de reproducción al cargar\",\"載入時保持播放狀態\":\"Mantener estado de reproducción al cargar\",\"Mantener estado de reproducción al cargar\":\"Mantener estado de reproducción al cargar\",\"Match to Deck\":\"Igualar al deck\",\"匹配到碟机\":\"Igualar al deck\",\"比對到碟機\":\"Igualar al deck\",\"Igualar al deck\":\"Igualar al deck\",\"Mid\":\"Medios\",\"中\":\"Medios\",\"Medios\":\"Medios\",\"Mixer\":\"Mezclador\",\"混音台\":\"Mezclador\",\"混音器\":\"Mezclador\",\"Mezclador\":\"Mezclador\",\"Motorized Platter Start\":\"Arranque del plato motorizado\",\"电动转盘启动\":\"Arranque del plato motorizado\",\"電動轉盤啟動\":\"Arranque del plato motorizado\",\"Arranque del plato motorizado\":\"Arranque del plato motorizado\",\"Name\":\"Nombre\",\"名称\":\"Nombre\",\"名稱\":\"Nombre\",\"Nombre\":\"Nombre\",\"Needle Lock\":\"Bloqueo de aguja\",\"唱针锁定\":\"Bloqueo de aguja\",\"唱針鎖定\":\"Bloqueo de aguja\",\"Bloqueo de aguja\":\"Bloqueo de aguja\",\"Network\":\"Red\",\"网络\":\"Red\",\"網路\":\"Red\",\"Red\":\"Red\",\"New features available\":\"Nuevas funciones disponibles\",\"有新功能可用\":\"Nuevas funciones disponibles\",\"Nuevas funciones disponibles\":\"Nuevas funciones disponibles\",\"No Files Found\":\"No se encontraron archivos\",\"未找到文件\":\"No se encontraron archivos\",\"找不到檔案\":\"No se encontraron archivos\",\"No se encontraron archivos\":\"No se encontraron archivos\",\"No History Lists Found\":\"No se encontraron listas de historial\",\"未找到历史列表\":\"No se encontraron listas de historial\",\"找不到歷史清單\":\"No se encontraron listas de historial\",\"No se encontraron listas de historial\":\"No se encontraron listas de historial\",\"No Playlists Found\":\"No se encontraron listas de reproducción\",\"未找到歌单\":\"No se encontraron listas de reproducción\",\"找不到歌單\":\"No se encontraron listas de reproducción\",\"No se encontraron listas de reproducción\":\"No se encontraron listas de reproducción\",\"No Search Results\":\"Sin resultados de búsqueda\",\"无搜索结果\":\"Sin resultados de búsqueda\",\"沒有搜尋結果\":\"Sin resultados de búsqueda\",\"Sin resultados de búsqueda\":\"Sin resultados de búsqueda\",\"No Tracks Found\":\"No se encontraron pistas\",\"未找到曲目\":\"No se encontraron pistas\",\"找不到曲目\":\"No se encontraron pistas\",\"No se encontraron pistas\":\"No se encontraron pistas\",\"No tracks on this folder level.\\\\nTracks may be contained in subfolders.\":\"No hay pistas en este nivel de carpeta.\\\\nLas pistas pueden estar en subcarpetas.\",\"此文件夹层级没有曲目。\\\\n曲目可能在子文件夹中。\":\"No hay pistas en este nivel de carpeta.\\\\nLas pistas pueden estar en subcarpetas.\",\"此資料夾層級沒有曲目。\\\\n曲目可能在子資料夾中。\":\"No hay pistas en este nivel de carpeta.\\\\nLas pistas pueden estar en subcarpetas.\",\"No hay pistas en este nivel de carpeta.\\\\nLas pistas pueden estar en subcarpetas.\":\"No hay pistas en este nivel de carpeta.\\\\nLas pistas pueden estar en subcarpetas.\",\"Select a year or month folder, or a history list to view history content.\":\"Selecciona una carpeta de año o mes, o una lista del historial, para ver su contenido.\",\"选择年份或月份文件夹，或历史记录列表，以查看历史内容。\":\"Selecciona una carpeta de año o mes, o una lista del historial, para ver su contenido.\",\"選擇年份或月份資料夾，或歷史紀錄清單，以查看歷史內容。\":\"Selecciona una carpeta de año o mes, o una lista del historial, para ver su contenido.\",\"Selecciona una carpeta de año o mes, o una lista del historial, para ver su contenido.\":\"Selecciona una carpeta de año o mes, o una lista del historial, para ver su contenido.\",\"No connection\":\"Sin conexión\",\"无连接\":\"Sin conexión\",\"沒有連線\":\"Sin conexión\",\"Sin conexión\":\"Sin conexión\",\"No network connection was detected.\":\"No se detectó ninguna conexión de red.\",\"未检测到网络连接。\":\"No se detectó ninguna conexión de red.\",\"未偵測到網路連線。\":\"No se detectó ninguna conexión de red.\",\"No se detectó ninguna conexión de red.\":\"No se detectó ninguna conexión de red.\",\"Not Enough Disk Space\":\"Espacio insuficiente en disco\",\"磁盘空间不足\":\"Espacio insuficiente en disco\",\"磁碟空間不足\":\"Espacio insuficiente en disco\",\"Espacio insuficiente en disco\":\"Espacio insuficiente en disco\",\"Nudge Sensitivity\":\"Sensibilidad de nudge\",\"微调灵敏度\":\"Sensibilidad de nudge\",\"微調靈敏度\":\"Sensibilidad de nudge\",\"Sensibilidad de nudge\":\"Sensibilidad de nudge\",\"Ok\":\"Aceptar\",\"确定\":\"Aceptar\",\"確定\":\"Aceptar\",\"Aceptar\":\"Aceptar\",\"On Air Mode\":\"Modo On Air\",\"On Air 模式\":\"Modo On Air\",\"Modo On Air\":\"Modo On Air\",\"Open\":\"Abrir\",\"打开\":\"Abrir\",\"開啟\":\"Abrir\",\"Abrir\":\"Abrir\",\"Other\":\"Otros\",\"其他\":\"Otros\",\"Otros\":\"Otros\",\"Output Equalizer\":\"Ecualizador de salida\",\"输出均衡器\":\"Ecualizador de salida\",\"輸出等化器\":\"Ecualizador de salida\",\"Ecualizador de salida\":\"Ecualizador de salida\",\"Pad Lock\":\"Bloqueo de pads\",\"打击垫锁定\":\"Bloqueo de pads\",\"打擊墊鎖定\":\"Bloqueo de pads\",\"Bloqueo de pads\":\"Bloqueo de pads\",\"Pairing Failed\":\"Error de emparejamiento\",\"配对失败\":\"Error de emparejamiento\",\"配對失敗\":\"Error de emparejamiento\",\"Error de emparejamiento\":\"Error de emparejamiento\",\"Password\":\"Contraseña\",\"密码\":\"Contraseña\",\"密碼\":\"Contraseña\",\"Contraseña\":\"Contraseña\",\"Paused\":\"En pausa\",\"已暂停\":\"En pausa\",\"已暫停\":\"En pausa\",\"En pausa\":\"En pausa\",\"Paused Hot Cue Behavior\":\"Comportamiento de Hot Cue en pausa\",\"暂停时 Hot Cue 行为\":\"Comportamiento de Hot Cue en pausa\",\"暫停時 Hot Cue 行為\":\"Comportamiento de Hot Cue en pausa\",\"Comportamiento de Hot Cue en pausa\":\"Comportamiento de Hot Cue en pausa\",\"Paused Saved Loop Behavior\":\"Comportamiento de Saved Loop en pausa\",\"暂停时 Saved Loop 行为\":\"Comportamiento de Saved Loop en pausa\",\"暫停時 Saved Loop 行為\":\"Comportamiento de Saved Loop en pausa\",\"Comportamiento de Saved Loop en pausa\":\"Comportamiento de Saved Loop en pausa\",\"Performance Pads\":\"Pads de actuación\",\"演奏打击垫\":\"Pads de actuación\",\"演奏打擊墊\":\"Pads de actuación\",\"Pads de actuación\":\"Pads de actuación\",\"Pitch Bend Behavior\":\"Comportamiento de Pitch Bend\",\"变速微调行为\":\"Comportamiento de Pitch Bend\",\"變速微調行為\":\"Comportamiento de Pitch Bend\",\"Comportamiento de Pitch Bend\":\"Comportamiento de Pitch Bend\",\"Pitch Control Type\":\"Tipo de control de pitch\",\"变速键功能\":\"Tipo de control de pitch\",\"變速鍵功能\":\"Tipo de control de pitch\",\"Tipo de control de pitch\":\"Tipo de control de pitch\",\"Pitch Range\":\"Rango de pitch\",\"变速范围\":\"Rango\",\"變速範圍\":\"Rango\",\"Rango de pitch\":\"Rango de pitch\",\"Platter Touch Sensitivity\":\"Sensibilidad táctil del plato\",\"转盘触摸灵敏度\":\"Sensibilidad táctil del plato\",\"轉盤觸控靈敏度\":\"Sensibilidad táctil del plato\",\"Sensibilidad táctil del plato\":\"Sensibilidad táctil del plato\",\"Player #\":\"Reproductor #\",\"碟机编号 #\":\"Reproductor #\",\"碟機編號 #\":\"Reproductor #\",\"Reproductor #\":\"Reproductor #\",\"Playhead Position\":\"Posición del cabezal\",\"播放头位置\":\"Posición del cabezal\",\"播放頭位置\":\"Posición del cabezal\",\"Posición del cabezal\":\"Posición del cabezal\",\"Playlists\":\"Listas\",\"歌单\":\"Listas\",\"歌單\":\"Listas\",\"Listas\":\"Listas\",\"Please check your internet connection.\":\"Comprueba tu conexión a internet.\",\"请检查网络连接。\":\"Comprueba tu conexión a internet.\",\"請檢查網路連線。\":\"Comprueba tu conexión a internet.\",\"Comprueba tu conexión a internet.\":\"Comprueba tu conexión a internet.\",\"Please wait...\":\"Espera, por favor…\",\"请稍候…\":\"Espera, por favor…\",\"請稍候…\":\"Espera, por favor…\",\"Espera, por favor…\":\"Espera, por favor…\",\"Preview Volume\":\"Volumen de preescucha\",\"预览音量\":\"Volumen de preescucha\",\"預覽音量\":\"Volumen de preescucha\",\"Volumen de preescucha\":\"Volumen de preescucha\",\"Quantize\":\"Cuantización\",\"量化\":\"Cuantización\",\"Cuantización\":\"Cuantización\",\"RESET\":\"RESTABLECER\",\"重置\":\"Restablecer\",\"重設\":\"Restablecer\",\"RESTABLECER\":\"RESTABLECER\",\"Read-only\":\"Solo lectura\",\"只读\":\"Solo lectura\",\"唯讀\":\"Solo lectura\",\"Solo lectura\":\"Solo lectura\",\"Reboot\":\"Reiniciar\",\"重启\":\"Reiniciar\",\"重新開機\":\"Reiniciar\",\"Reiniciar\":\"Reiniciar\",\"Record\":\"Grabar\",\"录音\":\"Grabación\",\"錄音\":\"Grabación\",\"Grabar\":\"Grabar\",\"Recording\":\"Grabación\",\"Grabación\":\"Grabación\",\"Recording Gain\":\"Ganancia de grabación\",\"录音增益\":\"Ganancia de grabación\",\"錄音增益\":\"Ganancia de grabación\",\"Ganancia de grabación\":\"Ganancia de grabación\",\"Reload\":\"Recargar\",\"重新加载\":\"Recargar\",\"重新載入\":\"Recargar\",\"Recargar\":\"Recargar\",\"Remind Later\":\"Recordar más tarde\",\"稍后提醒\":\"Recordar más tarde\",\"稍後提醒\":\"Recordar más tarde\",\"Recordar más tarde\":\"Recordar más tarde\",\"Reset\":\"Restablecer\",\"Restablecer\":\"Restablecer\",\"Reset Current View\":\"Restablecer vista actual\",\"重置当前视图\":\"Restablecer vista actual\",\"重設目前視圖\":\"Restablecer vista actual\",\"Restablecer vista actual\":\"Restablecer vista actual\",\"Save View\":\"Guardar vista\",\"保存视图\":\"Guardar vista\",\"儲存視圖\":\"Guardar vista\",\"Guardar vista\":\"Guardar vista\",\"Reset Played Tracks\":\"Restablecer pistas reproducidas\",\"重置已播放曲目\":\"Restablecer pistas reproducidas\",\"重設已播放曲目\":\"Restablecer pistas reproducidas\",\"Restablecer pistas reproducidas\":\"Restablecer pistas reproducidas\",\"Reset to Defaults\":\"Restablecer predeterminados\",\"恢复默认\":\"Predeterminado\",\"恢復預設\":\"Predeterminado\",\"Restablecer predeterminados\":\"Restablecer predeterminados\",\"Restart\":\"Reiniciar\",\"重新啟動\":\"Reiniciar\",\"RGB Waveform Creation\":\"Creación de forma de onda RGB\",\"生成 RGB 波形\":\"Creación de forma de onda RGB\",\"產生 RGB 波形\":\"Creación de forma de onda RGB\",\"Creación de forma de onda RGB\":\"Creación de forma de onda RGB\",\"RGB Waveforms and Track Overviews will be built when loading to deck.\":\"Las formas de onda RGB y resúmenes de pista se generarán al cargar en el deck.\",\"RGB 波形和曲目概览会在加载到碟机时生成。\":\"Las formas de onda RGB y resúmenes de pista se generarán al cargar en el deck.\",\"RGB 波形和曲目概覽會在載入碟機時產生。\":\"Las formas de onda RGB y resúmenes de pista se generarán al cargar en el deck.\",\"Las formas de onda RGB y resúmenes de pista se generarán al cargar en el deck.\":\"Las formas de onda RGB y resúmenes de pista se generarán al cargar en el deck.\",\"SELECT\":\"SELECCIONAR\",\"选择\":\"Seleccionar\",\"選擇\":\"Seleccionar\",\"SELECCIONAR\":\"SELECCIONAR\",\"Sampler Output\":\"Salida del sampler\",\"采样器输出\":\"Salida del sampler\",\"取樣器輸出\":\"Salida del sampler\",\"Salida del sampler\":\"Salida del sampler\",\"Sampler Volume\":\"Volumen del sampler\",\"采样器音量\":\"Volumen del sampler\",\"取樣器音量\":\"Volumen del sampler\",\"Volumen del sampler\":\"Volumen del sampler\",\"Saved Loop Behavior\":\"Comportamiento de Saved Loop\",\"Saved Loop 行为\":\"Comportamiento de Saved Loop\",\"Saved Loop 行為\":\"Comportamiento de Saved Loop\",\"Comportamiento de Saved Loop\":\"Comportamiento de Saved Loop\",\"Screen Saver Time\":\"Tiempo del salvapantallas\",\"屏保时间\":\"Tiempo del salvapantallas\",\"螢幕保護時間\":\"Tiempo del salvapantallas\",\"Tiempo del salvapantallas\":\"Tiempo del salvapantallas\",\"Search\":\"Buscar\",\"搜索\":\"BUSCAR\",\"搜尋\":\"BUSCAR\",\"Buscar\":\"Buscar\",\"Search All\":\"Buscar todo\",\"搜索全部\":\"Buscar todo\",\"搜尋全部\":\"Buscar todo\",\"Buscar todo\":\"Buscar todo\",\"Security\":\"Seguridad\",\"安全\":\"Protección\",\"安全性\":\"Seguridad\",\"Seguridad\":\"Seguridad\",\"Select\":\"Seleccionar\",\"Seleccionar\":\"Seleccionar\",\"Select Wi-Fi network\":\"Seleccionar red Wi-Fi\",\"选择 Wi-Fi 网络\":\"Seleccionar red Wi-Fi\",\"選擇 Wi-Fi 網路\":\"Seleccionar red Wi-Fi\",\"Seleccionar red Wi-Fi\":\"Seleccionar red Wi-Fi\",\"Select storage device\":\"Seleccionar dispositivo de almacenamiento\",\"选择存储设备\":\"Seleccionar dispositivo de almacenamiento\",\"選擇儲存裝置\":\"Seleccionar dispositivo de almacenamiento\",\"Seleccionar dispositivo de almacenamiento\":\"Seleccionar dispositivo de almacenamiento\",\"Select your Time Zone\":\"Selecciona tu zona horaria\",\"选择时区\":\"Selecciona tu zona horaria\",\"選擇時區\":\"Selecciona tu zona horaria\",\"Selecciona tu zona horaria\":\"Selecciona tu zona horaria\",\"Services\":\"Servicios\",\"服务\":\"Servicios\",\"服務\":\"Servicios\",\"Servicios\":\"Servicios\",\"Set Time Zone Manually\":\"Ajustar zona horaria manualmente\",\"手动设置时区\":\"Ajustar zona horaria manualmente\",\"手動設定時區\":\"Ajustar zona horaria manualmente\",\"Ajustar zona horaria manualmente\":\"Ajustar zona horaria manualmente\",\"Smart Scratch\":\"Smart Scratch\",\"智能搓碟\":\"Smart Scratch\",\"智慧刷碟\":\"Smart Scratch\",\"Smart Sync\":\"Smart Sync\",\"智能同步\":\"Smart Sync\",\"智慧同步\":\"Smart Sync\",\"Source\":\"Fuente\",\"来源\":\"Fuente\",\"來源\":\"Fuente\",\"Fuente\":\"Fuente\",\"Standard\":\"Estándar\",\"标准\":\"Normal\",\"標準\":\"Normal\",\"Estándar\":\"Estándar\",\"Start\":\"Iniciar\",\"开始\":\"Iniciar\",\"開始\":\"Iniciar\",\"Iniciar\":\"Iniciar\",\"Statistics\":\"Estadísticas\",\"统计\":\"Estadísticas\",\"統計\":\"Estadísticas\",\"Estadísticas\":\"Estadísticas\",\"Status\":\"Estado\",\"状态\":\"Estado\",\"狀態\":\"Estado\",\"Estado\":\"Estado\",\"Streaming\":\"Streaming\",\"流媒体\":\"Streaming\",\"串流\":\"Streaming\",\"Sync\":\"Sync\",\"同步\":\"Sync\",\"Sync Button Action\":\"Acción del botón Sync\",\"Sync 按钮动作\":\"Acción del botón Sync\",\"Sync 按鈕動作\":\"Acción del botón Sync\",\"Acción del botón Sync\":\"Acción del botón Sync\",\"Sync Indicator\":\"Indicador de sincronización\",\"同步指示\":\"Indicador de sincronización\",\"Indicador de sincronización\":\"Indicador de sincronización\",\"Sync Mode\":\"Modo de sincronización\",\"同步模式\":\"Modo de sincronización\",\"Modo de sincronización\":\"Modo de sincronización\",\"Sync Time\":\"Sincronizar hora\",\"同步时间\":\"Sincronizar hora\",\"同步時間\":\"Sincronizar hora\",\"Sincronizar hora\":\"Sincronizar hora\",\"System Date\":\"Fecha del sistema\",\"系统日期\":\"Fecha del sistema\",\"系統日期\":\"Fecha del sistema\",\"Fecha del sistema\":\"Fecha del sistema\",\"Time Format\":\"Formato de hora\",\"时间格式\":\"Formato de hora\",\"時間格式\":\"Formato de hora\",\"Formato de hora\":\"Formato de hora\",\"Time Zone\":\"Zona horaria\",\"时区\":\"Zona horaria\",\"時區\":\"Zona horaria\",\"Zona horaria\":\"Zona horaria\",\"Time/Date\":\"Hora/Fecha\",\"时间/日期\":\"Hora/Fecha\",\"時間/日期\":\"Hora/Fecha\",\"Hora/Fecha\":\"Hora/Fecha\",\"Touch deck to load playlist\":\"Toca el deck para cargar la lista de reproducción\",\"触摸碟机以加载歌单\":\"Toca el deck para cargar la lista de reproducción\",\"觸控碟機以載入歌單\":\"Toca el deck para cargar la lista de reproducción\",\"Toca el deck para cargar la lista de reproducción\":\"Toca el deck para cargar la lista de reproducción\",\"Track Download Failed\":\"Error al descargar la pista\",\"曲目下载失败\":\"Error al descargar la pista\",\"曲目下載失敗\":\"Error al descargar la pista\",\"Error al descargar la pista\":\"Error al descargar la pista\",\"Track End Warning\":\"Aviso de fin de pista\",\"曲目结束提醒\":\"Aviso de fin de pista\",\"曲目結束提醒\":\"Aviso de fin de pista\",\"Aviso de fin de pista\":\"Aviso de fin de pista\",\"Track Not Available\":\"Pista no disponible\",\"曲目不可用\":\"Pista no disponible\",\"曲目無法使用\":\"Pista no disponible\",\"Pista no disponible\":\"Pista no disponible\",\"Track Preview\":\"Preescucha de pista\",\"曲目预览\":\"Preescucha de pista\",\"曲目預覽\":\"Preescucha de pista\",\"Preescucha de pista\":\"Preescucha de pista\",\"Track Speed\":\"Velocidad de pista\",\"曲目速度\":\"Velocidad de pista\",\"Velocidad de pista\":\"Velocidad de pista\",\"Track Start Position\":\"Posición de inicio de pista\",\"曲目起始位置\":\"Posición de inicio de pista\",\"Posición de inicio de pista\":\"Posición de inicio de pista\",\"Track Title\":\"Título de pista\",\"曲目标题\":\"Título de pista\",\"曲目標題\":\"Título de pista\",\"Título de pista\":\"Título de pista\",\"Tracklist Waveform\":\"Forma de onda en lista de pistas\",\"曲目列表波形\":\"Forma de onda en lista de pistas\",\"Forma de onda en lista de pistas\":\"Forma de onda en lista de pistas\",\"Tracks\":\"Pistas\",\"曲目\":\"Pistas\",\"Pistas\":\"Pistas\",\"Treble\":\"Agudos\",\"高音\":\"Agudos\",\"Agudos\":\"Agudos\",\"UI Scale\":\"Escala de interfaz\",\"界面缩放\":\"Escala de interfaz\",\"介面縮放\":\"Escala de interfaz\",\"Escala de interfaz\":\"Escala de interfaz\",\"Turntable Mode\":\"Modo tocadiscos\",\"唱盘模式\":\"Modo tocadiscos\",\"唱盤模式\":\"Modo tocadiscos\",\"Modo tocadiscos\":\"Modo tocadiscos\",\"Update\":\"Actualizar\",\"更新\":\"Actualizar\",\"Actualizar\":\"Actualizar\",\"Update FW\":\"Actualizar firmware\",\"更新固件\":\"Actualizar firmware\",\"更新韌體\":\"Actualizar firmware\",\"Actualizar firmware\":\"Actualizar firmware\",\"Update Firmware\":\"Actualizar firmware\",\"Update Now\":\"Actualizar ahora\",\"立即更新\":\"Actualizar ahora\",\"Actualizar ahora\":\"Actualizar ahora\",\"Now\":\"Ahora\",\"立即\":\"Instantáneo\",\"Ahora\":\"Ahora\",\"Username\":\"Nombre de usuario\",\"用户名\":\"Nombre de usuario\",\"使用者名稱\":\"Nombre de usuario\",\"Nombre de usuario\":\"Nombre de usuario\",\"VU Meter Mode\":\"Modo vúmetro\",\"VU 表模式\":\"Modo vúmetro\",\"Modo vúmetro\":\"Modo vúmetro\",\"Waveform Orientation\":\"Orientación de forma de onda\",\"波形方向\":\"Orientación de forma de onda\",\"Orientación de forma de onda\":\"Orientación de forma de onda\",\"Waveform Style\":\"Estilo de forma de onda\",\"波形样式\":\"Estilo de forma de onda\",\"波形樣式\":\"Estilo de forma de onda\",\"Estilo de forma de onda\":\"Estilo de forma de onda\",\"Waveforms\":\"Formas de onda\",\"波形\":\"Formas de onda\",\"Formas de onda\":\"Formas de onda\",\"Wi-Fi Login Error\":\"Error de inicio de sesión Wi-Fi\",\"Wi-Fi 登录错误\":\"Error de inicio de sesión Wi-Fi\",\"Wi-Fi 登入錯誤\":\"Error de inicio de sesión Wi-Fi\",\"Error de inicio de sesión Wi-Fi\":\"Error de inicio de sesión Wi-Fi\",\"You're running the latest version\":\"Tienes la versión más reciente\",\"已是最新版本\":\"Tienes la versión más reciente\",\"Tienes la versión más reciente\":\"Tienes la versión más reciente\",\"Language\":\"Idioma\",\"语言\":\"Idioma\",\"語言\":\"Idioma\",\"Idioma\":\"Idioma\",\"My Playlists\":\"Mis listas de reproducción\",\"我的歌单\":\"Mis listas de reproducción\",\"我的歌單\":\"Mis listas de reproducción\",\"Mis listas de reproducción\":\"Mis listas de reproducción\",\"My Collection\":\"Mi colección\",\"我的收藏\":\"Mi colección\",\"Mi colección\":\"Mi colección\",\"On\":\"Activado\",\"开\":\"Activado\",\"開\":\"Activado\",\"Activado\":\"Activado\",\"Off\":\"Desactivado\",\"关\":\"Desactivado\",\"關\":\"Desactivado\",\"Desactivado\":\"Desactivado\",\"Yes\":\"Sí\",\"是\":\"Sí\",\"Sí\":\"Sí\",\"No\":\"No\",\"否\":\"No\",\"Light\":\"Claro\",\"浅色\":\"Claro\",\"淺色\":\"Claro\",\"Claro\":\"Claro\",\"Dark\":\"Oscuro\",\"深色\":\"Oscuro\",\"Oscuro\":\"Oscuro\",\"Control Center\":\"Centro de control\",\"控制中心\":\"Centro de control\",\"Centro de control\":\"Centro de control\",\"Layout\":\"Disposición\",\"布局\":\"Disposición\",\"版面\":\"Disposición\",\"Disposición\":\"Disposición\",\"Profile\":\"Perfil\",\"配置\":\"Perfil\",\"設定檔\":\"Perfil\",\"Perfil\":\"Perfil\",\"Settings\":\"Ajustes\",\"设置\":\"Ajustes\",\"設定\":\"Ajustes\",\"Ajustes\":\"Ajustes\",\"Display\":\"Pantalla\",\"显示\":\"Pantalla\",\"顯示\":\"Pantalla\",\"Pantalla\":\"Pantalla\",\"Library\":\"Biblioteca\",\"Biblioteca\":\"Biblioteca\",\"Playback\":\"Reproducción\",\"播放\":\"Reproducción\",\"Reproducción\":\"Reproducción\",\"Safety\":\"Protección\",\"Protección\":\"Protección\",\"Performance\":\"Actuación\",\"演奏\":\"Actuación\",\"Actuación\":\"Actuación\",\"Cues/Loops\":\"Cues / Loops\",\"Cue / Loop\":\"Cues / Loops\",\"Cues / Loops\":\"Cues / Loops\",\"Deck Colors\":\"Colores de deck\",\"碟机颜色\":\"Colores de deck\",\"碟機顏色\":\"Colores de deck\",\"Colores de deck\":\"Colores de deck\",\"Theme\":\"Tema\",\"主题\":\"Tema\",\"主題\":\"Tema\",\"Tema\":\"Tema\",\"Advanced\":\"Avanzado\",\"高级\":\"Avanzado\",\"進階\":\"Avanzado\",\"Avanzado\":\"Avanzado\",\"Fx\":\"FX\",\"效果\":\"FX\",\"FX\":\"FX\",\"Couldn't load the login code. Tap the code to retry.\":\"No se pudo cargar el código de inicio de sesión. Toca el código para reintentar.\",\"没能获取登录二维码，点一下二维码重试。\":\"No se pudo cargar el código de inicio de sesión. Toca el código para reintentar.\",\"沒能取得登入 QR Code，點一下 QR Code 重試。\":\"No se pudo cargar el código de inicio de sesión. Toca el código para reintentar.\",\"No se pudo cargar el código de inicio de sesión. Toca el código para reintentar.\":\"No se pudo cargar el código de inicio de sesión. Toca el código para reintentar.\",\"Confirm on your phone\":\"Confirma en tu teléfono\",\"请在手机上确认\":\"Confirma en tu teléfono\",\"請在手機上確認\":\"Confirma en tu teléfono\",\"Confirma en tu teléfono\":\"Confirma en tu teléfono\",\"Scan in the NetEase Cloud Music app, not with the camera or WeChat\":\"Escanea desde la app de NetEase Cloud Music, no con la cámara o WeChat\",\"用网易云音乐 App 的「扫一扫」扫码，不要用相机或微信\":\"Escanea desde la app de NetEase Cloud Music, no con la cámara o WeChat\",\"用網易雲音樂 App 的「掃一掃」掃碼，不要用相機或微信\":\"Escanea desde la app de NetEase Cloud Music, no con la cámara o WeChat\",\"Escanea desde la app de NetEase Cloud Music, no con la cámara o WeChat\":\"Escanea desde la app de NetEase Cloud Music, no con la cámara o WeChat\",\"Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.\":\"¿Solo un teléfono? Toma una foto a este código, luego en la app toca Escanear y elige la foto del Álbum.\",\"只有一部手机？先用相机拍下这个二维码，再在 App 的「扫一扫」里点「相册」选这张照片。\":\"¿Solo un teléfono? Toma una foto a este código, luego en la app toca Escanear y elige la foto del Álbum.\",\"只有一部手機？先用相機拍下這個 QR 碼，再在 App 的「掃一掃」裡點「相簿」選這張照片。\":\"¿Solo un teléfono? Toma una foto a este código, luego en la app toca Escanear y elige la foto del Álbum.\",\"¿Solo un teléfono? Toma una foto a este código, luego en la app toca Escanear y elige la foto del Álbum.\":\"¿Solo un teléfono? Toma una foto a este código, luego en la app toca Escanear y elige la foto del Álbum.\",\"Scan with your phone camera. Phone and deck must be on the same network.\":\"Escanea con la cámara de tu teléfono. El teléfono y el deck deben estar en la misma red.\",\"请用手机相机扫码。手机和碟机要连同一个 Wi-Fi。\":\"Escanea con la cámara de tu teléfono. El teléfono y el deck deben estar en la misma red.\",\"請用手機相機掃碼。手機和碟機要連同一個 Wi-Fi。\":\"Escanea con la cámara de tu teléfono. El teléfono y el deck deben estar en la misma red.\",\"Escanea con la cámara de tu teléfono. El teléfono y el deck deben estar en la misma red.\":\"Escanea con la cámara de tu teléfono. El teléfono y el deck deben estar en la misma red.\",\"Not now\":\"Ahora no\",\"暂不登录\":\"Ahora no\",\"暫不登入\":\"Ahora no\",\"Ahora no\":\"Ahora no\",\"Switch account\":\"Cambiar de cuenta\",\"切换账号\":\"Cambiar de cuenta\",\"切換帳號\":\"Cambiar de cuenta\",\"Cambiar de cuenta\":\"Cambiar de cuenta\",\"Scan to log in\":\"Entrar con QR\",\"扫码登录\":\"Entrar con QR\",\"掃碼登入\":\"Entrar con QR\",\"Entrar con QR\":\"Entrar con QR\",\"Connecting to\":\"Conectando a\",\"正在连接\":\"Conectando a\",\"正在連接\":\"Conectando a\",\"Conectando a\":\"Conectando a\",\"Waiting for confirmation\":\"Esperando confirmación\",\"等待确认\":\"Esperando confirmación\",\"等待確認\":\"Esperando confirmación\",\"Esperando confirmación\":\"Esperando confirmación\",\"WAITING FOR\":\"ESPERANDO A\",\"正在等待\":\"ESPERANDO A\",\"ESPERANDO A\":\"ESPERANDO A\",\"NetEase Cloud Music\":\"NetEase Cloud Music\",\"网易云音乐\":\"NetEase Cloud Music\",\"網易雲音樂\":\"NetEase Cloud Music\",\"Streaming Quality\":\"Calidad de streaming\",\"流媒体音质\":\"Calidad de streaming\",\"串流音質\":\"Calidad de streaming\",\"Calidad de streaming\":\"Calidad de streaming\",\"NetEase Download\":\"Descarga de NetEase\",\"网易云下载方式\":\"Descarga de NetEase\",\"網易雲下載方式\":\"Descarga de NetEase\",\"Descarga de NetEase\":\"Descarga de NetEase\",\"Official\":\"Oficial\",\"官方直下\":\"Oficial\",\"Oficial\":\"Oficial\",\"Deemix First\":\"Deemix primero\",\"Deemix 优先\":\"Deemix primero\",\"Deemix 優先\":\"Deemix primero\",\"Deemix primero\":\"Deemix primero\",\"Scan with your phone camera.\":\"Escanea con la cámara de tu teléfono.\",\"用手机相机扫码\":\"Escanea con la cámara de tu teléfono.\",\"用手機相機掃碼\":\"Escanea con la cámara de tu teléfono.\",\"Escanea con la cámara de tu teléfono.\":\"Escanea con la cámara de tu teléfono.\",\"Low\":\"Baja\",\"低\":\"Baja\",\"Baja\":\"Baja\",\"High\":\"Alta\",\"高\":\"Alta\",\"Alta\":\"Alta\",\"Max\":\"Máxima\",\"最高\":\"Máxima\",\"Máxima\":\"Máxima\",\"OmniSource (Drives in Streaming)\":\"OmniSource (unidades en streaming)\",\"OmniSource（在流媒体中显示 U 盘/SD）\":\"OmniSource (unidades en streaming)\",\"OmniSource（在串流中顯示 USB/SD）\":\"OmniSource (unidades en streaming)\",\"OmniSource (unidades en streaming)\":\"OmniSource (unidades en streaming)\",\"Master Soft Clipper\":\"Soft Clipper master\",\"0dB 防破音软限幅\":\"Soft Clipper master\",\"0dB 防破音軟限幅\":\"Soft Clipper master\",\"Soft Clipper master\":\"Soft Clipper master\",\"Auto-Gain\":\"Ganancia automática\",\"自动增益\":\"Ganancia automática\",\"自動增益\":\"Ganancia automática\",\"Ganancia automática\":\"Ganancia automática\",\"Hi-Fi Output\":\"Salida Hi-Fi\",\"Hi-Fi 高频补偿输出\":\"Salida Hi-Fi\",\"Hi-Fi 高頻補償輸出\":\"Salida Hi-Fi\",\"Salida Hi-Fi\":\"Salida Hi-Fi\",\"Pro DJ Link\":\"Pro DJ Link\",\"Remote Load (LAN API)\":\"Carga remota (API LAN)\",\"远程加载（局域网 API）\":\"Carga remota (API LAN)\",\"遠端載入（區域網路 API）\":\"Carga remota (API LAN)\",\"Carga remota (API LAN)\":\"Carga remota (API LAN)\",\"Lossless\":\"Sin pérdidas\",\"无损\":\"Sin pérdidas\",\"無損\":\"Sin pérdidas\",\"Sin pérdidas\":\"Sin pérdidas\",\"Stems\":\"Stems\",\"分轨 Stems\":\"Separar\",\"分軌 Stems\":\"Separar\",\"Checking GitHub…\":\"Comprobando GitHub…\",\"正在检查 GitHub…\":\"Comprobando GitHub…\",\"正在檢查 GitHub…\":\"Comprobando GitHub…\",\"Comprobando GitHub…\":\"Comprobando GitHub…\",\"Updating…\":\"Actualizando…\",\"正在更新…\":\"Actualizando…\",\"Actualizando…\":\"Actualizando…\",\"GitHub unreachable\":\"No se puede conectar con GitHub\",\"无法连接 GitHub\":\"No se puede conectar con GitHub\",\"無法連線 GitHub\":\"No se puede conectar con GitHub\",\"No se puede conectar con GitHub\":\"No se puede conectar con GitHub\",\"New release available:\":\"Nueva versión disponible:\",\"有新版本：\":\"Nueva versión disponible:\",\"Nueva versión disponible:\":\"Nueva versión disponible:\",\"Up to date\":\"Actualizado\",\"已是最新\":\"Actualizado\",\"Actualizado\":\"Actualizado\",\"no release found (no releases yet, or the repository is private)\":\"no se encontró ninguna versión (aún no hay versiones o el repositorio es privado)\",\"未找到发布版本（仓库还没有发布，或是私有仓库）\":\"no se encontró ninguna versión (aún no hay versiones o el repositorio es privado)\",\"未找到發佈版本（倉庫尚無發佈，或為私有倉庫）\":\"no se encontró ninguna versión (aún no hay versiones o el repositorio es privado)\",\"no se encontró ninguna versión (aún no hay versiones o el repositorio es privado)\":\"no se encontró ninguna versión (aún no hay versiones o el repositorio es privado)\",\"Update Failed\":\"Error al actualizar\",\"更新失败\":\"Error al actualizar\",\"更新失敗\":\"Error al actualizar\",\"Error al actualizar\":\"Error al actualizar\",\"update download failed\":\"error al descargar la actualización\",\"更新下载失败\":\"error al descargar la actualización\",\"更新下載失敗\":\"error al descargar la actualización\",\"error al descargar la actualización\":\"error al descargar la actualización\",\"update download too large\":\"archivo de actualización demasiado grande\",\"更新文件过大\":\"archivo de actualización demasiado grande\",\"更新檔案過大\":\"archivo de actualización demasiado grande\",\"archivo de actualización demasiado grande\":\"archivo de actualización demasiado grande\",\"update refused: this release is not signed\":\"actualización rechazada: esta versión no está firmada\",\"已拒绝更新：此版本没有签名\":\"actualización rechazada: esta versión no está firmada\",\"已拒絕更新：此版本沒有簽章\":\"actualización rechazada: esta versión no está firmada\",\"actualización rechazada: esta versión no está firmada\":\"actualización rechazada: esta versión no está firmada\",\"update refused: the release signature is not valid\":\"actualización rechazada: la firma de la versión no es válida\",\"已拒绝更新：版本签名无效\":\"actualización rechazada: la firma de la versión no es válida\",\"已拒絕更新：版本簽章無效\":\"actualización rechazada: la firma de la versión no es válida\",\"actualización rechazada: la firma de la versión no es válida\":\"actualización rechazada: la firma de la versión no es válida\",\"update refused: this build has no trusted release key\":\"actualización rechazada: esta compilación no tiene clave de lanzamiento de confianza\",\"已拒绝更新：此固件没有内置可信发布密钥\":\"actualización rechazada: esta compilación no tiene clave de lanzamiento de confianza\",\"已拒絕更新：此韌體沒有內建可信發佈金鑰\":\"actualización rechazada: esta compilación no tiene clave de lanzamiento de confianza\",\"actualización rechazada: esta compilación no tiene clave de lanzamiento de confianza\":\"actualización rechazada: esta compilación no tiene clave de lanzamiento de confianza\",\"update refused: the file is not in the signed checksum list\":\"actualización rechazada: el archivo no está en la lista de sumas de verificación firmada\",\"已拒绝更新：文件不在已签名的校验清单中\":\"actualización rechazada: el archivo no está en la lista de sumas de verificación firmada\",\"已拒絕更新：檔案不在已簽章的校驗清單中\":\"actualización rechazada: el archivo no está en la lista de sumas de verificación firmada\",\"actualización rechazada: el archivo no está en la lista de sumas de verificación firmada\":\"actualización rechazada: el archivo no está en la lista de sumas de verificación firmada\",\"update refused: the file does not match the signed checksum\":\"actualización rechazada: el archivo no coincide con la suma de verificación firmada\",\"已拒绝更新：文件与已签名的校验值不符\":\"actualización rechazada: el archivo no coincide con la suma de verificación firmada\",\"已拒絕更新：檔案與已簽章的校驗值不符\":\"actualización rechazada: el archivo no coincide con la suma de verificación firmada\",\"actualización rechazada: el archivo no coincide con la suma de verificación firmada\":\"actualización rechazada: el archivo no coincide con la suma de verificación firmada\",\"update refused: this release is not newer than the installed one\":\"actualización rechazada: esta versión no es más reciente que la instalada\",\"已拒绝更新：此版本不比已安装的版本新\":\"actualización rechazada: esta versión no es más reciente que la instalada\",\"已拒絕更新：此版本不比已安裝的版本新\":\"actualización rechazada: esta versión no es más reciente que la instalada\",\"actualización rechazada: esta versión no es más reciente que la instalada\":\"actualización rechazada: esta versión no es más reciente que la instalada\",\"update refused: the signature is for a different release\":\"actualización rechazada: la firma corresponde a otra versión\",\"已拒绝更新：签名属于另一个发布版本\":\"actualización rechazada: la firma corresponde a otra versión\",\"已拒絕更新：簽章屬於另一個發佈版本\":\"actualización rechazada: la firma corresponde a otra versión\",\"actualización rechazada: la firma corresponde a otra versión\":\"actualización rechazada: la firma corresponde a otra versión\",\"update refused: not enough free space on the deck\":\"actualización rechazada: no hay suficiente espacio libre en el deck\",\"已拒绝更新：碟机剩余空间不足\":\"actualización rechazada: no hay suficiente espacio libre en el deck\",\"已拒絕更新：碟機剩餘空間不足\":\"actualización rechazada: no hay suficiente espacio libre en el deck\",\"actualización rechazada: no hay suficiente espacio libre en el deck\":\"actualización rechazada: no hay suficiente espacio libre en el deck\",\"Send Anonymous Usage Statistics\":\"Enviar estadísticas de uso anónimas\",\"发送匿名使用统计\":\"Enviar estadísticas de uso anónimas\",\"傳送匿名使用統計\":\"Enviar estadísticas de uso anónimas\",\"Enviar estadísticas de uso anónimas\":\"Enviar estadísticas de uso anónimas\",\"Debug Information\":\"Información de depuración\",\"调试信息\":\"Información de depuración\",\"除錯資訊\":\"Información de depuración\",\"Información de depuración\":\"Información de depuración\",\"Save to Source\":\"Guardar en fuente\",\"保存到来源\":\"Guardar en fuente\",\"儲存到來源\":\"Guardar en fuente\",\"Guardar en fuente\":\"Guardar en fuente\",\"Other Available Updates\":\"Otras actualizaciones disponibles\",\"其他可用更新\":\"Otras actualizaciones disponibles\",\"Otras actualizaciones disponibles\":\"Otras actualizaciones disponibles\",\"No updates available\":\"No hay actualizaciones disponibles\",\"没有可用更新\":\"No hay actualizaciones\",\"沒有可用更新\":\"No hay actualizaciones\",\"No hay actualizaciones disponibles\":\"No hay actualizaciones disponibles\",\"Screen Brightness\":\"Brillo de pantalla\",\"屏幕亮度\":\"Brillo de pantalla\",\"螢幕亮度\":\"Brillo de pantalla\",\"Brillo de pantalla\":\"Brillo de pantalla\",\"Screen (Plugged In)\":\"Pantalla (Conectado a la corriente)\",\"屏幕（接通电源）\":\"Pantalla (Conectado a la corriente)\",\"螢幕（接上電源）\":\"Pantalla (Conectado a la corriente)\",\"Pantalla (Conectado a la corriente)\":\"Pantalla (Conectado a la corriente)\",\"Screen (Battery)\":\"Pantalla (Batería)\",\"屏幕（电池）\":\"Pantalla (Batería)\",\"螢幕（電池）\":\"Pantalla (Batería)\",\"Pantalla (Batería)\":\"Pantalla (Batería)\",\"Checking...\":\"Comprobando…\",\"正在检查…\":\"Comprobando…\",\"正在檢查…\":\"Comprobando…\",\"Comprobando…\":\"Comprobando…\",\"Options\":\"Opciones\",\"选项\":\"Opciones\",\"選項\":\"Opciones\",\"Opciones\":\"Opciones\",\"This will wipe all user settings and passwords from this device and restore it to its factory default configuration. The device will reboot during this process.\":\"Esto borrará todos los ajustes de usuario y contraseñas de este dispositivo y lo restaurará a su configuración predeterminada de fábrica. El dispositivo se reiniciará durante este proceso.\",\"这将清除本设备上的所有用户设置和密码，并恢复出厂默认配置。设备会在此过程中重启。\":\"Esto borrará todos los ajustes de usuario y contraseñas de este dispositivo y lo restaurará a su configuración predeterminada de fábrica. El dispositivo se reiniciará durante este proceso.\",\"這將清除本裝置上的所有使用者設定與密碼，並恢復原廠預設設定。裝置會在此過程中重新啟動。\":\"Esto borrará todos los ajustes de usuario y contraseñas de este dispositivo y lo restaurará a su configuración predeterminada de fábrica. El dispositivo se reiniciará durante este proceso.\",\"Esto borrará todos los ajustes de usuario y contraseñas de este dispositivo y lo restaurará a su configuración predeterminada de fábrica. El dispositivo se reiniciará durante este proceso.\":\"Esto borrará todos los ajustes de usuario y contraseñas de este dispositivo y lo restaurará a su configuración predeterminada de fábrica. El dispositivo se reiniciará durante este proceso.\",\"Version: ${version}\":\"Versión: ${version}\",\"版本：${version}\":\"Versión: ${version}\",\"Versión: ${version}\":\"Versión: ${version}\",\"Prepare\":\"Preparar\",\"准备\":\"Preparar\",\"準備\":\"Preparar\",\"Preparar\":\"Preparar\",\"The QR code expired.\":\"El código QR ha caducado.\",\"二维码已过期。\":\"El código QR ha caducado.\",\"QR Code 已過期。\":\"El código QR ha caducado.\",\"El código QR ha caducado.\":\"El código QR ha caducado.\",\"Tap for a new QR code\":\"Toca para obtener un nuevo código QR\",\"点这里换一个新二维码\":\"Toca para obtener un nuevo código QR\",\"點這裡換一個新 QR Code\":\"Toca para obtener un nuevo código QR\",\"Toca para obtener un nuevo código QR\":\"Toca para obtener un nuevo código QR\",\"4-Deck Role\":\"Rol de 4 decks\",\"四轨角色\":\"Rol de 4 decks\",\"四軌角色\":\"Rol de 4 decks\",\"Rol de 4 decks\":\"Rol de 4 decks\",\"Auto\":\"Automático\",\"自动\":\"Automático\",\"自動\":\"Automático\",\"Automático\":\"Automático\",\"Turn Off\":\"Apagar\",\"关机\":\"Apagar\",\"關機\":\"Apagar\",\"Apagar\":\"Apagar\",\"Power\":\"Energía\",\"电源\":\"Energía\",\"電源\":\"Energía\",\"Energía\":\"Energía\",\"Censor Button Behavior\":\"Comportamiento del botón Censor\",\"Censor 键行为\":\"Comportamiento del botón Censor\",\"Censor 鍵行為\":\"Comportamiento del botón Censor\",\"Comportamiento del botón Censor\":\"Comportamiento del botón Censor\",\"Silent Cue\":\"Silent Cue\",\"静音 Cue\":\"Silent Cue\",\"靜音 Cue\":\"Silent Cue\",\"Waveform Zoom\":\"Zoom de onda\",\"波形缩放\":\"Zoom de onda\",\"波形縮放\":\"Zoom de onda\",\"Zoom de onda\":\"Zoom de onda\",\"Open Library\":\"Abrir biblioteca\",\"打开曲库\":\"Abrir biblioteca\",\"開啟曲庫\":\"Abrir biblioteca\",\"Abrir biblioteca\":\"Abrir biblioteca\",\"Master Limiter\":\"Limitador master\",\"原厂主输出限幅 (dB)\":\"Limitador master\",\"原廠主輸出限幅 (dB)\":\"Limitador master\",\"Limitador master\":\"Limitador master\",\"Web Console\":\"Consola web\",\"网页控制台\":\"Consola web\",\"網頁控制台\":\"Consola web\",\"Consola web\":\"Consola web\",\"Access Code\":\"Código de acceso\",\"访问码\":\"Código de acceso\",\"存取碼\":\"Código de acceso\",\"Código de acceso\":\"Código de acceso\",\"Trigger Source\":\"Fuente de disparo\",\"触发来源\":\"Fuente de disparo\",\"觸發來源\":\"Fuente de disparo\",\"Fuente de disparo\":\"Fuente de disparo\",\"Fader Echo\":\"Fader Echo\",\"推子回音\":\"Fader Echo\",\"推桿回音\":\"Fader Echo\",\"Fader Echo: Up\":\"Fader Echo: subir\",\"推子回音：仅竖推\":\"Fader Echo: subir\",\"推桿回音：僅豎推\":\"Fader Echo: subir\",\"Fader Echo: subir\":\"Fader Echo: subir\",\"Fader Echo: All\":\"Fader Echo: todos\",\"推子回音：全部\":\"Fader Echo: todos\",\"推桿回音：全部\":\"Fader Echo: todos\",\"Fader Echo: todos\":\"Fader Echo: todos\",\"All Faders\":\"Todos\",\"全部推子\":\"Todos\",\"全部推桿\":\"Todos\",\"Todos\":\"Todos\",\"Upfader Only\":\"Solo upfader\",\"仅竖推\":\"Solo upfader\",\"僅豎推\":\"Solo upfader\",\"Solo upfader\":\"Solo upfader\",\"Upfader\":\"Upfader\",\"竖推\":\"Upfader\",\"豎推\":\"Upfader\",\"All\":\"Todos\",\"全部\":\"Todos\",\"Pad LED Brightness\":\"Brillo LED de pads\",\"打击垫亮度\":\"Brillo LED de pads\",\"打擊墊亮度\":\"Brillo LED de pads\",\"Brillo LED de pads\":\"Brillo LED de pads\",\"Dual-Column Browser\":\"Navegador de dos columnas\",\"双栏浏览\":\"Navegador de dos columnas\",\"雙欄瀏覽\":\"Navegador de dos columnas\",\"Navegador de dos columnas\":\"Navegador de dos columnas\",\"Beat Jump Pad Bank\":\"Banco de pads Beat Jump\",\"节拍跳跃打击垫\":\"Banco de pads Beat Jump\",\"節拍跳躍打擊墊\":\"Banco de pads Beat Jump\",\"Banco de pads Beat Jump\":\"Banco de pads Beat Jump\",\"Swap Loop / Beat Jump\":\"Intercambiar Loop / Beat Jump\",\"互换循环 / 节拍跳跃\":\"Intercambiar Loop / Beat Jump\",\"互換循環 / 節拍跳躍\":\"Intercambiar Loop / Beat Jump\",\"Intercambiar Loop / Beat Jump\":\"Intercambiar Loop / Beat Jump\",\"Reverse Jog Wheel\":\"Invertir rueda jog\",\"反转转盘方向\":\"Invertir rueda jog\",\"反轉轉盤方向\":\"Invertir rueda jog\",\"Invertir rueda jog\":\"Invertir rueda jog\",\"Reverse Left Jog Wheel\":\"Invertir rueda jog izquierda\",\"反转左侧转盘方向\":\"Invertir rueda jog izquierda\",\"反轉左側轉盤方向\":\"Invertir rueda jog izquierda\",\"Invertir rueda jog izquierda\":\"Invertir rueda jog izquierda\",\"Reverse Right Jog Wheel\":\"Invertir rueda jog derecha\",\"反转右侧转盘方向\":\"Invertir rueda jog derecha\",\"反轉右側轉盤方向\":\"Invertir rueda jog derecha\",\"Invertir rueda jog derecha\":\"Invertir rueda jog derecha\",\"Sync Guard Tolerance\":\"Tolerancia de Sync Guard\",\"同步保护容差\":\"Tolerancia de Sync Guard\",\"同步保護容差\":\"Tolerancia de Sync Guard\",\"Tolerancia de Sync Guard\":\"Tolerancia de Sync Guard\",\"Restore BPM on Sync Off\":\"Restaurar BPM al apagar Sync\",\"关闭 Sync 时恢复原 BPM\":\"Restaurar BPM al apagar Sync\",\"關閉 Sync 時還原原 BPM\":\"Restaurar BPM al apagar Sync\",\"Restaurar BPM al apagar Sync\":\"Restaurar BPM al apagar Sync\",\"Stems EQ\":\"Stems EQ\",\"分轨 EQ\":\"Stems EQ\",\"分軌 EQ\":\"Stems EQ\",\"Stems EQ Mode\":\"Modo Stems EQ\",\"分轨 EQ 模式\":\"Modo Stems EQ\",\"分軌 EQ 模式\":\"Modo Stems EQ\",\"Modo Stems EQ\":\"Modo Stems EQ\",\"Color FX Style\":\"Estilo Color FX\",\"先锋风格效果 (Color FX)\":\"Estilo Color FX\",\"先鋒風格效果 (Color FX)\":\"Estilo Color FX\",\"Estilo Color FX\":\"Estilo Color FX\",\"Spiral\":\"Spiral\",\"Pitch Echo\":\"Pitch Echo\",\"Slip Roll\":\"Slip Roll\",\"Dub Echo\":\"Dub Echo\",\"Space\":\"Space\",\"ENGINEX VIEW PRESET\":\"PREAJUSTE DE VISTA ENGINEX\",\"ENGINEX 视图预设\":\"PREAJUSTE DE VISTA ENGINEX\",\"ENGINEX 視圖預設\":\"PREAJUSTE DE VISTA ENGINEX\",\"PREAJUSTE DE VISTA ENGINEX\":\"PREAJUSTE DE VISTA ENGINEX\",\"Stems LAN renderer online:\":\"Renderizador LAN de Stems en línea:\",\"局域网分轨主机在线：\":\"Renderizador LAN de Stems en línea:\",\"區域網路分軌主機在線：\":\"Renderizador LAN de Stems en línea:\",\"Renderizador LAN de Stems en línea:\":\"Renderizador LAN de Stems en línea:\",\"Stems LAN renderer offline:\":\"Renderizador LAN de Stems desconectado:\",\"局域网分轨主机离线：\":\"Renderizador LAN de Stems desconectado:\",\"區域網路分軌主機離線：\":\"Renderizador LAN de Stems desconectado:\",\"Renderizador LAN de Stems desconectado:\":\"Renderizador LAN de Stems desconectado:\",\"On-deck stems (basic quality). For high-quality stems, run the EngineX Stems service on a computer on the same network.\":\"Stems en el deck (calidad básica). Para mayor calidad, ejecuta EngineX Stems en un ordenador de la misma red.\",\"本机分轨（基础音质）。如需高音质分轨，请在同一局域网的电脑上运行 EngineX Stems 服务。\":\"Stems en el deck (calidad básica). Para mayor calidad, ejecuta EngineX Stems en un ordenador de la misma red.\",\"本機分軌（基礎音質）。如需高音質分軌，請在同一區域網路的電腦上執行 EngineX Stems 服務。\":\"Stems en el deck (calidad básica). Para mayor calidad, ejecuta EngineX Stems en un ordenador de la misma red.\",\"Stems en el deck (calidad básica). Para mayor calidad, ejecuta EngineX Stems en un ordenador de la misma red.\":\"Stems en el deck (calidad básica). Para mayor calidad, ejecuta EngineX Stems en un ordenador de la misma red.\",\"High-quality stems:\":\"Stems de alta calidad:\",\"高音质分轨：\":\"Stems de alta calidad:\",\"高音質分軌：\":\"Stems de alta calidad:\",\"Stems de alta calidad:\":\"Stems de alta calidad:\",\"On-deck stems (basic quality): %1 only offers hpss, which is not used.\":\"Stems en el deck (calidad básica): %1 solo ofrece hpss, que no se utiliza.\",\"本机分轨（基础音质）：%1 只提供 hpss，不会使用。\":\"Stems en el deck (calidad básica): %1 solo ofrece hpss, que no se utiliza.\",\"本機分軌（基礎音質）：%1 只提供 hpss，不會使用。\":\"Stems en el deck (calidad básica): %1 solo ofrece hpss, que no se utiliza.\",\"Stems en el deck (calidad básica): %1 solo ofrece hpss, que no se utiliza.\":\"Stems en el deck (calidad básica): %1 solo ofrece hpss, que no se utiliza.\",\"For high-quality stems, that computer needs the htdemucs model.\":\"Para stems de alta calidad, ese ordenador necesita el modelo htdemucs.\",\"如需高音质分轨，该电脑需要安装 htdemucs 模型。\":\"Para stems de alta calidad, ese ordenador necesita el modelo htdemucs.\",\"如需高音質分軌，該電腦需要安裝 htdemucs 模型。\":\"Para stems de alta calidad, ese ordenador necesita el modelo htdemucs.\",\"Para stems de alta calidad, ese ordenador necesita el modelo htdemucs.\":\"Para stems de alta calidad, ese ordenador necesita el modelo htdemucs.\",\"~%1 min\":\"~%1 min\",\"约 %1 分钟\":\"~%1 min\",\"約 %1 分鐘\":\"~%1 min\",\"<1 min\":\"<1 min\",\"不到 1 分钟\":\"<1 min\",\"不到 1 分鐘\":\"<1 min\",\"Both decks are playing. Free one deck, then tap Stems again\":\"Los dos decks están sonando. Libera uno y vuelve a pulsar Stems\",\"两台都在播放，空出一台再点 Stems\":\"Los dos decks están sonando. Libera uno y vuelve a pulsar Stems\",\"兩台都在播放，空出一台再點 Stems\":\"Los dos decks están sonando. Libera uno y vuelve a pulsar Stems\",\"Los dos decks están sonando. Libera uno y vuelve a pulsar Stems\":\"Los dos decks están sonando. Libera uno y vuelve a pulsar Stems\",\"All decks are playing. Free one deck, then tap Stems again\":\"Todos los decks están sonando. Libera uno y vuelve a pulsar Stems\",\"所有碟机都在播放，空出一台再点 Stems\":\"Todos los decks están sonando. Libera uno y vuelve a pulsar Stems\",\"所有碟機都在播放，空出一台再點 Stems\":\"Todos los decks están sonando. Libera uno y vuelve a pulsar Stems\",\"Todos los decks están sonando. Libera uno y vuelve a pulsar Stems\":\"Todos los decks están sonando. Libera uno y vuelve a pulsar Stems\",\"Download failed\":\"Descarga fallida\",\"下载失败\":\"Descarga fallida\",\"下載失敗\":\"Descarga fallida\",\"Descarga fallida\":\"Descarga fallida\",\"Stem\":\"Separar\",\"Separar\":\"Separar\",\"Cue Countdown\":\"Cuenta atrás de Cue\",\"热标拍数倒数\":\"Cuenta atrás de Hot Cue\",\"熱標拍數倒數\":\"Cuenta atrás de Hot Cue\",\"Cuenta atrás de Cue\":\"Cuenta atrás de Cue\",\"Mixer Menu\":\"Menú del mezclador\",\"混音台菜单\":\"Menú del mezclador\",\"混音器選單\":\"Menú del mezclador\",\"Menú del mezclador\":\"Menú del mezclador\",\"Mixer Settings\":\"Ajustes del mezclador\",\"混音台设置\":\"Ajustes del mezclador\",\"混音器設定\":\"Ajustes del mezclador\",\"Ajustes del mezclador\":\"Ajustes del mezclador\",\"Channels\":\"Canales\",\"通道\":\"Canal\",\"Canales\":\"Canales\",\"Input\":\"Entrada\",\"输入\":\"Entrada\",\"輸入\":\"Entrada\",\"Entrada\":\"Entrada\",\"Player\":\"Reproductor\",\"Reproductor\":\"Reproductor\",\"Line In\":\"Entrada de línea\",\"线路输入\":\"Entrada de línea\",\"線路輸入\":\"Entrada de línea\",\"Entrada de línea\":\"Entrada de línea\",\"Engine\":\"Engine\",\"Shadow Deck Mode\":\"Modo Shadow Deck\",\"影子轨模式\":\"Modo Shadow Deck\",\"影子軌模式\":\"Modo Shadow Deck\",\"Modo Shadow Deck\":\"Modo Shadow Deck\",\"Auto: copyable tracks load locally like a local deck; uncopyable CDJ tracks show CDJ waveforms\":\"Auto: las pistas que se pueden copiar se cargan como en un deck local; las de CDJ que no se pueden copiar muestran la forma de onda del CDJ\",\"自动：对端曲目可拷贝时由本机加载（同本机显示）；无法拷贝时显示 CDJ 波形\":\"Auto: las pistas que se pueden copiar se cargan como en un deck local; las de CDJ que no se pueden copiar muestran la forma de onda del CDJ\",\"自動：對端曲目可複製時由本機載入（同本機顯示）；無法複製時顯示 CDJ 波形\":\"Auto: las pistas que se pueden copiar se cargan como en un deck local; las de CDJ que no se pueden copiar muestran la forma de onda del CDJ\",\"Auto: las pistas que se pueden copiar se cargan como en un deck local; las de CDJ que no se pueden copiar muestran la forma de onda del CDJ\":\"Auto: las pistas que se pueden copiar se cargan como en un deck local; las de CDJ que no se pueden copiar muestran la forma de onda del CDJ\",\"All Engine Mode: Engine loads every source and shows it exactly like a local deck\":\"Modo todo Engine: Engine carga todas las fuentes y las muestra igual que un deck local\",\"全部 Engine 模式：所有对端曲目均由本机加载，与本机显示一模一样\":\"Modo todo Engine: Engine carga todas las fuentes y las muestra igual que un deck local\",\"全部 Engine 模式：所有對端曲目均由本機載入，與本機顯示一模一樣\":\"Modo todo Engine: Engine carga todas las fuentes y las muestra igual que un deck local\",\"Modo todo Engine: Engine carga todas las fuentes y las muestra igual que un deck local\":\"Modo todo Engine: Engine carga todas las fuentes y las muestra igual que un deck local\",\"All CDJ Mode: no track is loaded for any source (CDJ / Pro DJ Link view)\":\"Modo todo CDJ: no se carga ninguna pista de ninguna fuente (vista CDJ / Pro DJ Link)\",\"全部 CDJ 模式：不加载对端音频，一律显示 CDJ 式波形\":\"Modo todo CDJ: no se carga ninguna pista de ninguna fuente (vista CDJ / Pro DJ Link)\",\"全部 CDJ 模式：不載入對端音訊，一律顯示 CDJ 式波形\":\"Modo todo CDJ: no se carga ninguna pista de ninguna fuente (vista CDJ / Pro DJ Link)\",\"Modo todo CDJ: no se carga ninguna pista de ninguna fuente (vista CDJ / Pro DJ Link)\":\"Modo todo CDJ: no se carga ninguna pista de ninguna fuente (vista CDJ / Pro DJ Link)\",\"All Engine Mode\":\"Modo todo Engine\",\"全部 Engine 模式\":\"Modo todo Engine\",\"Modo todo Engine\":\"Modo todo Engine\",\"All CDJ Mode\":\"Modo todo CDJ\",\"全部 CDJ 模式\":\"Modo todo CDJ\",\"Modo todo CDJ\":\"Modo todo CDJ\",\"All Engine Mode: no CDJ waveform on Line In\":\"Modo todo Engine: sin forma de onda de CDJ en la entrada de línea\",\"全部 Engine 模式下 Line In 不显示 CDJ 波形\":\"Modo todo Engine: sin forma de onda de CDJ en la entrada de línea\",\"全部 Engine 模式下 Line In 不顯示 CDJ 波形\":\"Modo todo Engine: sin forma de onda de CDJ en la entrada de línea\",\"Modo todo Engine: sin forma de onda de CDJ en la entrada de línea\":\"Modo todo Engine: sin forma de onda de CDJ en la entrada de línea\",\"Downloading\":\"Descargando\",\"Descargando\":\"Descargando\",\"Loading\":\"Cargando\",\"正在加载\":\"Cargando\",\"正在載入\":\"Cargando\",\"Cargando\":\"Cargando\",\"Waiting for source analysis\":\"Esperando el análisis de la fuente\",\"等待源碟机分析波形\":\"Esperando el análisis de la fuente\",\"等待來源碟機分析波形\":\"Esperando el análisis de la fuente\",\"Esperando el análisis de la fuente\":\"Esperando el análisis de la fuente\",\"Failed to open file within appropriate time.\":\"No se pudo abrir el archivo a tiempo.\",\"未能在规定时间内打开文件。\":\"No se pudo abrir el archivo a tiempo.\",\"未能在規定時間內開啟檔案。\":\"No se pudo abrir el archivo a tiempo.\",\"No se pudo abrir el archivo a tiempo.\":\"No se pudo abrir el archivo a tiempo.\",\"Could not load via network.\":\"No se pudo cargar por la red.\",\"无法通过网络加载。\":\"No se pudo cargar por la red.\",\"無法透過網路載入。\":\"No se pudo cargar por la red.\",\"No se pudo cargar por la red.\":\"No se pudo cargar por la red.\",\"Retrying…\":\"Reintentando…\",\"正在重试…\":\"Reintentando…\",\"正在重試…\":\"Reintentando…\",\"Reintentando…\":\"Reintentando…\",\"Streaming: no file to copy from CDJ.\":\"Streaming: no hay archivo que copiar del CDJ.\",\"流媒体：CDJ 无文件可拷贝。\":\"Streaming: no hay archivo que copiar del CDJ.\",\"串流：CDJ 無檔案可複製。\":\"Streaming: no hay archivo que copiar del CDJ.\",\"Streaming: no hay archivo que copiar del CDJ.\":\"Streaming: no hay archivo que copiar del CDJ.\",\"rekordbox Link: no file to copy from CDJ.\":\"rekordbox Link: no hay archivo que copiar del CDJ.\",\"rekordbox Link：CDJ 无文件可拷贝。\":\"rekordbox Link: no hay archivo que copiar del CDJ.\",\"rekordbox Link：CDJ 無檔案可複製。\":\"rekordbox Link: no hay archivo que copiar del CDJ.\",\"rekordbox Link: no hay archivo que copiar del CDJ.\":\"rekordbox Link: no hay archivo que copiar del CDJ.\",\"CD or 2nd USB: no file to copy from CDJ.\":\"CD o 2.º USB: no hay archivo que copiar del CDJ.\",\"CD 或第二 USB：CDJ 无文件可拷贝。\":\"CD o 2.º USB: no hay archivo que copiar del CDJ.\",\"CD 或第二 USB：CDJ 無檔案可複製。\":\"CD o 2.º USB: no hay archivo que copiar del CDJ.\",\"CD o 2.º USB: no hay archivo que copiar del CDJ.\":\"CD o 2.º USB: no hay archivo que copiar del CDJ.\",\"Restart Engine to apply? Playback will stop.\":\"¿Reiniciar Engine para aplicarlo? La reproducción se detendrá.\",\"需要重启 Engine，播放会中断。\":\"¿Reiniciar Engine para aplicarlo? La reproducción se detendrá.\",\"需要重新啟動 Engine，播放會中斷。\":\"¿Reiniciar Engine para aplicarlo? La reproducción se detendrá.\",\"¿Reiniciar Engine para aplicarlo? La reproducción se detendrá.\":\"¿Reiniciar Engine para aplicarlo? La reproducción se detendrá.\",\"PERFORMANCE LAYOUT\":\"DISPOSICIÓN DE ACTUACIÓN\",\"演出布局\":\"DISPOSICIÓN DE ACTUACIÓN\",\"演出配置\":\"DISPOSICIÓN DE ACTUACIÓN\",\"DISPOSICIÓN DE ACTUACIÓN\":\"DISPOSICIÓN DE ACTUACIÓN\",\"DECK BEHAVIOR\":\"COMPORTAMIENTO DEL DECK\",\"碟机行为\":\"COMPORTAMIENTO DEL DECK\",\"碟機行為\":\"COMPORTAMIENTO DEL DECK\",\"COMPORTAMIENTO DEL DECK\":\"COMPORTAMIENTO DEL DECK\",\"Deck Type\":\"Tipo de deck\",\"碟机视图\":\"Tipo de deck\",\"碟機視圖\":\"Tipo de deck\",\"Tipo de deck\":\"Tipo de deck\",\"Deck Layout\":\"Disposición de decks\",\"碟机排列\":\"Disposición de decks\",\"碟機排列\":\"Disposición de decks\",\"Disposición de decks\":\"Disposición de decks\",\"Performance Library\":\"Biblioteca de actuación\",\"同屏曲库\":\"Biblioteca de actuación\",\"同屏曲庫\":\"Biblioteca de actuación\",\"Biblioteca de actuación\":\"Biblioteca de actuación\",\"Main FX\":\"FX principales\",\"主效果栏\":\"FX principales\",\"主效果欄\":\"FX principales\",\"FX principales\":\"FX principales\",\"Pitch Bend → Beat Jump\":\"Pitch Bend → Beat Jump\",\"Pitch Bend 按键改为 Beat Jump\":\"Pitch Bend → Beat Jump\",\"Pitch Bend 按鍵改為 Beat Jump\":\"Pitch Bend → Beat Jump\",\"FX Slot 1\":\"Ranura FX 1\",\"FX 槽位 1\":\"Ranura FX 1\",\"Ranura FX 1\":\"Ranura FX 1\",\"FX Slot 2\":\"Ranura FX 2\",\"FX 槽位 2\":\"Ranura FX 2\",\"Ranura FX 2\":\"Ranura FX 2\",\"FX Slot 3\":\"Ranura FX 3\",\"FX 槽位 3\":\"Ranura FX 3\",\"Ranura FX 3\":\"Ranura FX 3\",\"FX Slot 4\":\"Ranura FX 4\",\"FX 槽位 4\":\"Ranura FX 4\",\"Ranura FX 4\":\"Ranura FX 4\",\"Enable for Dual Deck\":\"Activar para doble deck\",\"启用双层播放\":\"Activar para doble deck\",\"啟用雙層播放\":\"Activar para doble deck\",\"Activar para doble deck\":\"Activar para doble deck\",\"Deck Swap\":\"Intercambio de decks\",\"左右层互换\":\"Intercambio de decks\",\"左右層互換\":\"Intercambio de decks\",\"Intercambio de decks\":\"Intercambio de decks\",\"X Fader\":\"X-Fader\",\"交叉推子\":\"Crossfader\",\"交叉推桿\":\"Crossfader\",\"X-Fader\":\"X-Fader\",\"X Fader Contour\":\"Curva del crossfader\",\"交叉推子曲线\":\"Curva del crossfader\",\"交叉推桿曲線\":\"Curva del crossfader\",\"Curva del crossfader\":\"Curva del crossfader\",\"Stop Time\":\"Tiempo de parada\",\"停盘时间\":\"Tiempo de parada\",\"停盤時間\":\"Tiempo de parada\",\"Tiempo de parada\":\"Tiempo de parada\",\"FAST\":\"RÁPIDO\",\"快\":\"Rápido\",\"RÁPIDO\":\"RÁPIDO\",\"SLOW\":\"LENTO\",\"慢\":\"LENTO\",\"LENTO\":\"LENTO\",\"Split Cue\":\"Cue dividido\",\"分离监听\":\"Cue dividido\",\"分離監聽\":\"Cue dividido\",\"Cue dividido\":\"Cue dividido\",\"Software FX\":\"FX de software\",\"软件效果\":\"FX de software\",\"軟體效果\":\"FX de software\",\"FX de software\":\"FX de software\",\"Open Recording\":\"Abrir grabación\",\"打开录音\":\"Abrir grabación\",\"開啟錄音\":\"Abrir grabación\",\"Abrir grabación\":\"Abrir grabación\",\"Mic\":\"Mic\",\"麦克风\":\"Micrófono\",\"麥克風\":\"Micrófono\",\"Mic / Aux\":\"Mic / Aux\",\"麦克风 / Aux\":\"Mic / Aux\",\"麥克風 / Aux\":\"Mic / Aux\",\"Cue/Loop Quantization\":\"Cuantización de Cue/Loop\",\"Cue/Loop 量化精度\":\"Cuantización de Cue/Loop\",\"Cuantización de Cue/Loop\":\"Cuantización de Cue/Loop\",\"Link Beat Jump / Loop Size Controls\":\"Vincular controles de Beat Jump / tamaño de loop\",\"联动节拍跳跃与 Loop 长度\":\"Vincular controles de Beat Jump / tamaño de loop\",\"連動節拍跳躍與 Loop 長度\":\"Vincular controles de Beat Jump / tamaño de loop\",\"Vincular controles de Beat Jump / tamaño de loop\":\"Vincular controles de Beat Jump / tamaño de loop\",\"Smart Loops\":\"Loops inteligentes\",\"智能 Loop\":\"Loops inteligentes\",\"智慧 Loop\":\"Loops inteligentes\",\"Loops inteligentes\":\"Loops inteligentes\",\"Move Cue to Loop In\":\"Mover Cue al Loop In\",\"Cue 移至 Loop 起点\":\"Mover Cue al Loop In\",\"Cue 移至 Loop 起點\":\"Mover Cue al Loop In\",\"Mover Cue al Loop In\":\"Mover Cue al Loop In\",\"Hot Cue Countdown\":\"Cuenta atrás de Hot Cue\",\"Cuenta atrás de Hot Cue\":\"Cuenta atrás de Hot Cue\",\"Collection Browse Behavior\":\"Comportamiento al explorar la colección\",\"曲库浏览方式\":\"Comportamiento al explorar la colección\",\"曲庫瀏覽方式\":\"Comportamiento al explorar la colección\",\"Comportamiento al explorar la colección\":\"Comportamiento al explorar la colección\",\"Track Overview Style\":\"Estilo del resumen de pista\",\"曲目概览样式\":\"Estilo del resumen de pista\",\"曲目概覽樣式\":\"Estilo del resumen de pista\",\"Estilo del resumen de pista\":\"Estilo del resumen de pista\",\"Stems List\":\"Lista de Stems\",\"Stems 分轨列表\":\"Lista de Stems\",\"Stems 分軌列表\":\"Lista de Stems\",\"Lista de Stems\":\"Lista de Stems\",\"Contour\":\"Curva\",\"Curva\":\"Curva\",\"X-Fader Cut In Length Left\":\"Corte del crossfader izquierdo\",\"交叉推子左侧切入行程\":\"Corte del crossfader izquierdo\",\"交叉推桿左側切入行程\":\"Corte del crossfader izquierdo\",\"Corte del crossfader izquierdo\":\"Corte del crossfader izquierdo\",\"X-Fader Cut In Length Right\":\"Corte del crossfader derecho\",\"交叉推子右侧切入行程\":\"Corte del crossfader derecho\",\"交叉推桿右側切入行程\":\"Corte del crossfader derecho\",\"Corte del crossfader derecho\":\"Corte del crossfader derecho\",\"EQ Type\":\"Tipo de EQ\",\"均衡器类型\":\"Tipo de EQ\",\"等化器類型\":\"Tipo de EQ\",\"Tipo de EQ\":\"Tipo de EQ\",\"ISO EQ Low Xover\":\"Corte bajo del EQ ISO\",\"ISO 低频分频点\":\"Corte bajo del EQ ISO\",\"ISO 低頻分頻點\":\"Corte bajo del EQ ISO\",\"Corte bajo del EQ ISO\":\"Corte bajo del EQ ISO\",\"ISO EQ High Xover\":\"Corte alto del EQ ISO\",\"ISO 高频分频点\":\"Corte alto del EQ ISO\",\"ISO 高頻分頻點\":\"Corte alto del EQ ISO\",\"Corte alto del EQ ISO\":\"Corte alto del EQ ISO\",\"Filter Resonance\":\"Resonancia del filtro\",\"滤波器谐振\":\"Resonancia del filtro\",\"濾波器諧振\":\"Resonancia del filtro\",\"Resonancia del filtro\":\"Resonancia del filtro\",\"Filter Extreme Type\":\"Tipo de extremo del filtro\",\"滤波极值行为\":\"Tipo de extremo\",\"濾波極值行為\":\"Tipo de extremo\",\"Tipo de extremo del filtro\":\"Tipo de extremo del filtro\",\"Aux EQ\":\"EQ de Aux\",\"Aux 均衡器\":\"EQ de Aux\",\"Aux 等化器\":\"EQ de Aux\",\"EQ de Aux\":\"EQ de Aux\",\"Smart Headphone Cue\":\"Cue de auriculares inteligente\",\"智能耳机监听\":\"Cue de auriculares inteligente\",\"智慧耳機監聽\":\"Cue de auriculares inteligente\",\"Cue de auriculares inteligente\":\"Cue de auriculares inteligente\",\"Split Cue Output\":\"Salida de Cue dividido\",\"分离监听输出\":\"Salida de Cue dividido\",\"分離監聽輸出\":\"Salida de Cue dividido\",\"Salida de Cue dividido\":\"Salida de Cue dividido\",\"Sum Main Out to Mono\":\"Salida master en mono\",\"主输出合并单声道\":\"Salida master en mono\",\"主輸出合併單聲道\":\"Salida master en mono\",\"Salida master en mono\":\"Salida master en mono\",\"BPM Effects\":\"Efectos BPM\",\"节拍效果 (BPM FX)\":\"Efectos BPM\",\"節拍效果 (BPM FX)\":\"Efectos BPM\",\"Efectos BPM\":\"Efectos BPM\",\"Effect Select Behavior\":\"Comportamiento al elegir efecto\",\"效果切换行为\":\"Comportamiento al elegir efecto\",\"效果切換行為\":\"Comportamiento al elegir efecto\",\"Comportamiento al elegir efecto\":\"Comportamiento al elegir efecto\",\"Mirror Favorite FX Banks\":\"Reflejar bancos de FX favoritos\",\"镜像常用效果组\":\"Reflejar bancos de FX favoritos\",\"鏡像常用效果組\":\"Reflejar bancos de FX favoritos\",\"Reflejar bancos de FX favoritos\":\"Reflejar bancos de FX favoritos\",\"Sweep Effects\":\"Efectos de barrido\",\"滤波效果 (Sweep FX)\":\"Efectos de barrido\",\"濾波效果 (Sweep FX)\":\"Efectos de barrido\",\"Efectos de barrido\":\"Efectos de barrido\",\"FX Noise Volume\":\"Volumen del ruido de FX\",\"Noise 效果音量\":\"Volumen del ruido de FX\",\"Volumen del ruido de FX\":\"Volumen del ruido de FX\",\"Fader Effects\":\"Efectos de fader\",\"推子效果 (Fader FX)\":\"Efectos de fader\",\"推桿效果 (Fader FX)\":\"Efectos de fader\",\"Efectos de fader\":\"Efectos de fader\",\"Disarm After Trigger\":\"Desarmar tras disparar\",\"触发后自动解除\":\"Desarmar tras disparar\",\"觸發後自動解除\":\"Desarmar tras disparar\",\"Desarmar tras disparar\":\"Desarmar tras disparar\",\"Reset Effects to Default Settings\":\"Restablecer efectos a valores predeterminados\",\"恢复效果默认设置\":\"Restablecer efectos a valores predeterminados\",\"恢復效果預設設定\":\"Restablecer efectos a valores predeterminados\",\"Restablecer efectos a valores predeterminados\":\"Restablecer efectos a valores predeterminados\",\"Jump −\":\"Salto −\",\"跳拍 −\":\"Salto −\",\"Salto −\":\"Salto −\",\"Jump +\":\"Salto +\",\"跳拍 +\":\"Salto +\",\"Salto +\":\"Salto +\",\"Sweep FX\":\"FX de barrido\",\"滤波效果\":\"FX de barrido\",\"濾波效果\":\"FX de barrido\",\"FX de barrido\":\"FX de barrido\",\"Resonance\":\"Resonancia\",\"谐振\":\"Resonancia\",\"諧振\":\"Resonancia\",\"Resonancia\":\"Resonancia\",\"PX Delay Time Mode\":\"Modo de tiempo de delay PX\",\"先锋效果延时模式 (PX)\":\"Modo de tiempo de delay PX\",\"先鋒效果延遲模式 (PX)\":\"Modo de tiempo de delay PX\",\"Modo de tiempo de delay PX\":\"Modo de tiempo de delay PX\",\"PX Delay Time (ms)\":\"Tiempo de delay PX (ms)\",\"先锋效果延时 (ms)\":\"Tiempo de delay PX (ms)\",\"先鋒效果延遲 (ms)\":\"Tiempo de delay PX (ms)\",\"Tiempo de delay PX (ms)\":\"Tiempo de delay PX (ms)\",\"Spiral / Pitch Echo / Dub Echo only; stock Beat FX stay in beats\":\"Solo Spiral / Pitch Echo / Dub Echo; los Beat FX originales siguen en beats\",\"仅作用于 Spiral / Pitch Echo / Dub Echo；原厂效果仍按节拍同步\":\"Solo Spiral / Pitch Echo / Dub Echo; los Beat FX originales siguen en beats\",\"僅作用於 Spiral / Pitch Echo / Dub Echo；原廠效果仍依節拍同步\":\"Solo Spiral / Pitch Echo / Dub Echo; los Beat FX originales siguen en beats\",\"Solo Spiral / Pitch Echo / Dub Echo; los Beat FX originales siguen en beats\":\"Solo Spiral / Pitch Echo / Dub Echo; los Beat FX originales siguen en beats\",\"Default (Off)\":\"Predeterminado (desactivado)\",\"默认（关闭）\":\"Predeterminado (desactivado)\",\"預設（關閉）\":\"Predeterminado (desactivado)\",\"Predeterminado (desactivado)\":\"Predeterminado (desactivado)\",\"Milliseconds (ms)\":\"Milisegundos\",\"毫秒（ms）\":\"Milisegundos\",\"Milisegundos\":\"Milisegundos\",\"Time (ms)\":\"Tiempo (ms)\",\"时间（ms）\":\"Tiempo (ms)\",\"時間（ms）\":\"Tiempo (ms)\",\"Tiempo (ms)\":\"Tiempo (ms)\",\"OFFLINE · \":\"SIN CONEXIÓN · \",\"离线 · \":\"SIN CONEXIÓN · \",\"離線 · \":\"SIN CONEXIÓN · \",\"SIN CONEXIÓN · \":\"SIN CONEXIÓN · \",\"REMOTE\":\"REMOTO\",\"仅曲目信息\":\"REMOTO\",\"僅曲目資訊\":\"REMOTO\",\"REMOTO\":\"REMOTO\",\"OVERVIEW\":\"RESUMEN\",\"概览波形\":\"RESUMEN\",\"概覽波形\":\"RESUMEN\",\"RESUMEN\":\"RESUMEN\",\"Loading…\":\"Cargando…\",\"Layer A\":\"Layer A\",\"Layer B\":\"Layer B\",\"Deck 3/4\":\"Deck 3/4\",\"碟机 3/4\":\"Deck 3/4\",\"碟機 3/4\":\"Deck 3/4\",\"DECK \":\"DECK \",\"碟机 \":\"REPRODUCTOR \",\"碟機 \":\"REPRODUCTOR \",\"PLAYER \":\"REPRODUCTOR \",\"REPRODUCTOR \":\"REPRODUCTOR \",\"ENGINE CONNECT\":\"ENGINE CONNECT\",\"CHANNEL ASSIGNMENT\":\"ASIGNACIÓN DE CANALES\",\"通道分配\":\"ASIGNACIÓN DE CANALES\",\"ASIGNACIÓN DE CANALES\":\"ASIGNACIÓN DE CANALES\",\"None\":\"Ninguno\",\"无\":\"Ninguno\",\"無\":\"Ninguno\",\"Ninguno\":\"Ninguno\",\"MUTE\":\"MUTE\",\"静音\":\"MUTE\",\"靜音\":\"MUTE\",\"LATCH\":\"LATCH\",\"锁定\":\"Bloquear\",\"鎖定\":\"Bloquear\",\"Extreme Type\":\"Tipo de extremo\",\"Tipo de extremo\":\"Tipo de extremo\",\"Volume\":\"Volumen\",\"音量\":\"Volumen\",\"Volumen\":\"Volumen\",\"Crossfader\":\"Crossfader\",\"Crossfader Reverse\":\"Invertir crossfader\",\"反转交叉推子\":\"Invertir crossfader\",\"反轉交叉推桿\":\"Invertir crossfader\",\"Invertir crossfader\":\"Invertir crossfader\",\"Microphone\":\"Micrófono\",\"Micrófono\":\"Micrófono\",\"Output\":\"Salida\",\"输出\":\"Salida\",\"輸出\":\"Salida\",\"Salida\":\"Salida\",\"Computer\":\"Ordenador\",\"电脑\":\"Ordenador\",\"電腦\":\"Ordenador\",\"Ordenador\":\"Ordenador\",\"Crossfader Assign\":\"Asignación al crossfader\",\"交叉推子分配\":\"Asignación al crossfader\",\"交叉推桿分配\":\"Asignación al crossfader\",\"Asignación al crossfader\":\"Asignación al crossfader\",\"FX Assign\":\"Asignación de FX\",\"效果器分配\":\"Asignación de FX\",\"Asignación de FX\":\"Asignación de FX\",\"X-Fader Contour\":\"Curva del crossfader\",\"Fader Start Left\":\"Fader Start izquierdo\",\"左侧推子启动\":\"Fader Start izquierdo\",\"左側推桿啟動\":\"Fader Start izquierdo\",\"Fader Start izquierdo\":\"Fader Start izquierdo\",\"Fader Start Right\":\"Fader Start derecho\",\"右侧推子启动\":\"Fader Start derecho\",\"右側推桿啟動\":\"Fader Start derecho\",\"Fader Start derecho\":\"Fader Start derecho\",\"General\":\"General\",\"常规\":\"General\",\"一般\":\"General\",\"Routing\":\"Enrutamiento\",\"输出路由\":\"Enrutamiento\",\"輸出路由\":\"Enrutamiento\",\"Enrutamiento\":\"Enrutamiento\",\"Main VU Meter\":\"Vúmetro master\",\"主输出电平表\":\"Vúmetro master\",\"主輸出電平表\":\"Vúmetro master\",\"Vúmetro master\":\"Vúmetro master\",\"Main Output Boost\":\"Refuerzo de la salida master\",\"主输出增益\":\"Refuerzo de la salida master\",\"主輸出增益\":\"Refuerzo de la salida master\",\"Refuerzo de la salida master\":\"Refuerzo de la salida master\",\"Send to Zone Out\":\"Enviar a salida de zona\",\"发送至副区输出\":\"Enviar a salida de zona\",\"傳送至副區輸出\":\"Enviar a salida de zona\",\"Enviar a salida de zona\":\"Enviar a salida de zona\",\"Anti-Feedback\":\"Antirrealimentación\",\"啸叫抑制\":\"Supresor de realimentación\",\"回授抑制\":\"Supresor de realimentación\",\"Antirrealimentación\":\"Antirrealimentación\",\"Feedback Suppressor\":\"Supresor de realimentación\",\"Supresor de realimentación\":\"Supresor de realimentación\",\"Talkover Level\":\"Nivel de Talkover\",\"Talkover 衰减量\":\"Nivel de Talkover\",\"Talkover 衰減量\":\"Nivel de Talkover\",\"Nivel de Talkover\":\"Nivel de Talkover\",\"Talkover Resume\":\"Recuperación de Talkover\",\"Talkover 恢复速度\":\"Recuperación de Talkover\",\"Talkover 恢復速度\":\"Recuperación de Talkover\",\"Recuperación de Talkover\":\"Recuperación de Talkover\",\"Send to\":\"Enviar a\",\"发送至\":\"Enviar a\",\"傳送至\":\"Enviar a\",\"Enviar a\":\"Enviar a\",\"Send to Speakers\":\"Enviar a altavoces\",\"发送至主音箱\":\"Enviar a altavoces\",\"傳送至主喇叭\":\"Enviar a altavoces\",\"Enviar a altavoces\":\"Enviar a altavoces\",\"Send to Booth\":\"Enviar a cabina\",\"发送至监听音箱\":\"Enviar a cabina\",\"傳送至監聽喇叭\":\"Enviar a cabina\",\"Enviar a cabina\":\"Enviar a cabina\",\"Send to Booth & Speakers\":\"Enviar a cabina y altavoces\",\"发送至监听与主音箱\":\"Enviar a cabina y altavoces\",\"傳送至監聽與主喇叭\":\"Enviar a cabina y altavoces\",\"Enviar a cabina y altavoces\":\"Enviar a cabina y altavoces\",\"Send to Headphones\":\"Enviar a auriculares\",\"发送至耳机\":\"Enviar a auriculares\",\"傳送至耳機\":\"Enviar a auriculares\",\"Enviar a auriculares\":\"Enviar a auriculares\",\"Send to Zone\":\"Enviar a zona\",\"发送至副区\":\"Enviar a zona\",\"傳送至副區\":\"Enviar a zona\",\"Enviar a zona\":\"Enviar a zona\",\"View %1\":\"Vista %1\",\"视图 %1\":\"Vista %1\",\"視圖 %1\":\"Vista %1\",\"Vista %1\":\"Vista %1\",\"Dismiss\":\"Descartar\",\"Descartar\":\"Descartar\",\"Authorize\":\"Autorizar\",\"授权\":\"Autorizar\",\"授權\":\"Autorizar\",\"Autorizar\":\"Autorizar\",\"Start your journey\":\"Empezar\",\"开始使用\":\"Empezar\",\"開始使用\":\"Empezar\",\"Empezar\":\"Empezar\",\"Clear Stem Render Queue?\":\"¿Vaciar la cola de Stems?\",\"清空 Stems 分轨队列？\":\"¿Vaciar la cola de Stems?\",\"清空 Stems 分軌佇列？\":\"¿Vaciar la cola de Stems?\",\"¿Vaciar la cola de Stems?\":\"¿Vaciar la cola de Stems?\",\"Clearing the render will clear queued stem tracks and stop any rendering in progress.\":\"Vaciar la cola eliminará las pistas de Stems en espera y detendrá cualquier renderizado en curso.\",\"清空后将移除排队中的曲目并停止当前正在进行的 Stems 分轨。\":\"Vaciar la cola eliminará las pistas de Stems en espera y detendrá cualquier renderizado en curso.\",\"清空後將移除排隊中的曲目並停止目前進行中的 Stems 分軌。\":\"Vaciar la cola eliminará las pistas de Stems en espera y detendrá cualquier renderizado en curso.\",\"Vaciar la cola eliminará las pistas de Stems en espera y detendrá cualquier renderizado en curso.\":\"Vaciar la cola eliminará las pistas de Stems en espera y detendrá cualquier renderizado en curso.\",\"Please connect to the internet to sync the time.\":\"Conéctate a internet para sincronizar la hora.\",\"请连接网络以同步时间。\":\"Conéctate a internet para sincronizar la hora.\",\"請連線至網路以同步時間。\":\"Conéctate a internet para sincronizar la hora.\",\"Conéctate a internet para sincronizar la hora.\":\"Conéctate a internet para sincronizar la hora.\",\"Failed to set Time Zone.\":\"No se pudo ajustar la zona horaria.\",\"设置时区失败。\":\"No se pudo ajustar la zona horaria.\",\"設定時區失敗。\":\"No se pudo ajustar la zona horaria.\",\"No se pudo ajustar la zona horaria.\":\"No se pudo ajustar la zona horaria.\",\"Deck 1\":\"Deck 1\",\"碟机 1\":\"Deck 1\",\"碟機 1\":\"Deck 1\",\"Deck 2\":\"Deck 2\",\"碟机 2\":\"Deck 2\",\"碟機 2\":\"Deck 2\",\"Deck 3\":\"Deck 3\",\"碟机 3\":\"Deck 3\",\"碟機 3\":\"Deck 3\",\"Deck 4\":\"Deck 4\",\"碟机 4\":\"Deck 4\",\"碟機 4\":\"Deck 4\",\"Channel 1\":\"Canal 1\",\"通道 1\":\"Can 1\",\"Canal 1\":\"Canal 1\",\"Channel 2\":\"Canal 2\",\"通道 2\":\"Can 2\",\"Canal 2\":\"Canal 2\",\"Channel 3\":\"Canal 3\",\"通道 3\":\"Can 3\",\"Canal 3\":\"Canal 3\",\"Channel 4\":\"Canal 4\",\"通道 4\":\"Can 4\",\"Canal 4\":\"Canal 4\",\"Ch 1\":\"Can 1\",\"Can 1\":\"Can 1\",\"Ch 2\":\"Can 2\",\"Can 2\":\"Can 2\",\"Ch 3\":\"Can 3\",\"Can 3\":\"Can 3\",\"Ch 4\":\"Can 4\",\"Can 4\":\"Can 4\",\"Classic\":\"Clásico\",\"经典\":\"Clásico\",\"經典\":\"Clásico\",\"Clásico\":\"Clásico\",\"Wave\":\"Onda\",\"波形模式\":\"Onda\",\"Onda\":\"Onda\",\"Art\":\"Carátula\",\"封面模式\":\"Carátula\",\"Carátula\":\"Carátula\",\"Single\":\"Simple\",\"单层\":\"Simple\",\"單層\":\"Simple\",\"Simple\":\"Simple\",\"Dual (Stacked)\":\"Doble (apilado)\",\"双层（上下）\":\"Doble (apilado)\",\"雙層（上下）\":\"Doble (apilado)\",\"Doble (apilado)\":\"Doble (apilado)\",\"Dual (Grouped)\":\"Doble (agrupado)\",\"双层（并排）\":\"Doble (agrupado)\",\"雙層（並排）\":\"Doble (agrupado)\",\"Doble (agrupado)\":\"Doble (agrupado)\",\"Dual\":\"Doble\",\"双轨\":\"Doble\",\"雙軌\":\"Doble\",\"Doble\":\"Doble\",\"Quad\":\"Cuádruple\",\"四轨\":\"Cuádruple\",\"四軌\":\"Cuádruple\",\"Cuádruple\":\"Cuádruple\",\"2 Decks\":\"2 decks\",\"2 轨\":\"2 decks\",\"2 軌\":\"2 decks\",\"2 decks\":\"2 decks\",\"4 Decks\":\"4 decks\",\"4 轨\":\"4 decks\",\"4 軌\":\"4 decks\",\"4 decks\":\"4 decks\",\"2 Waveforms\":\"2 ondas\",\"2 条波形\":\"2 ondas\",\"2 條波形\":\"2 ondas\",\"2 ondas\":\"2 ondas\",\"4 Waveforms\":\"4 ondas\",\"4 条波形\":\"4 ondas\",\"4 條波形\":\"4 ondas\",\"4 ondas\":\"4 ondas\",\"Horizontal\":\"Horizontal\",\"横向\":\"Horizontal\",\"橫向\":\"Horizontal\",\"Vertical\":\"Vertical\",\"纵向\":\"Vertical\",\"縱向\":\"Vertical\",\"Regular\":\"Sin cambiar\",\"正常\":\"Sin cambiar\",\"Sin cambiar\":\"Sin cambiar\",\"Swapped\":\"Intercambiado\",\"互换\":\"Intercambiado\",\"互換\":\"Intercambiado\",\"Intercambiado\":\"Intercambiado\",\"Save to my drive\":\"Guardar en mi unidad\",\"保存到 U 盘\":\"Guardar en mi unidad\",\"儲存至隨身碟\":\"Guardar en mi unidad\",\"Guardar en mi unidad\":\"Guardar en mi unidad\",\"Saved\":\"Guardado\",\"已保存\":\"Guardado\",\"已儲存\":\"Guardado\",\"Guardado\":\"Guardado\",\"Load drive profile to device?\":\"¿Cargar en el dispositivo el perfil de la unidad?\",\"将 U 盘中的配置加载到本机？\":\"¿Cargar en el dispositivo el perfil de la unidad?\",\"將隨身碟中的設定檔載入至本機？\":\"¿Cargar en el dispositivo el perfil de la unidad?\",\"¿Cargar en el dispositivo el perfil de la unidad?\":\"¿Cargar en el dispositivo el perfil de la unidad?\",\"Normal\":\"Normal\",\"Instant\":\"Instantáneo\",\"Instantáneo\":\"Instantáneo\",\"Motor Torque\":\"Par del motor\",\"转盘扭矩\":\"Par del motor\",\"轉盤扭力\":\"Par del motor\",\"Par del motor\":\"Par del motor\",\"Cue Position\":\"Posición Cue\",\"Cue 点\":\"Posición Cue\",\"Cue 點\":\"Posición Cue\",\"Posición Cue\":\"Posición Cue\",\"Track Start\":\"Inicio de pista\",\"曲目开头\":\"Inicio de pista\",\"曲目開頭\":\"Inicio de pista\",\"Inicio de pista\":\"Inicio de pista\",\"Censor\":\"Censor\",\"消音倒放\":\"Censor\",\"Acapella/Instrumental FX\":\"FX Acapella/Instrumental\",\"人声/伴奏分轨效果\":\"FX Acapella/Instrumental\",\"人聲/伴奏分軌效果\":\"FX Acapella/Instrumental\",\"FX Acapella/Instrumental\":\"FX Acapella/Instrumental\",\"Primary\":\"Principal\",\"主按钮\":\"Principal\",\"主按鈕\":\"Principal\",\"Principal\":\"Principal\",\"Min\":\"Mín.\",\"最低\":\"Mín.\",\"Mín.\":\"Mín.\",\"Bar\":\"Compás\",\"小节\":\"Compás\",\"小節\":\"Compás\",\"Compás\":\"Compás\",\"Beat\":\"Beat\",\"节拍\":\"Beat\",\"節拍\":\"Beat\",\"Tempo\":\"Tempo\",\"速度\":\"Tempo\",\"Toggle\":\"Alternar\",\"直接切换\":\"Alternar\",\"直接切換\":\"Alternar\",\"Alternar\":\"Alternar\",\"Shift Disable\":\"Desactivar con Shift\",\"Shift 关闭\":\"Desactivar con Shift\",\"Shift 關閉\":\"Desactivar con Shift\",\"Desactivar con Shift\":\"Desactivar con Shift\",\"Pitch Bend\":\"Pitch Bend\",\"变速微调\":\"Pitch Bend\",\"變速微調\":\"Pitch Bend\",\"Range\":\"Rango\",\"Rango\":\"Rango\",\"Fixed\":\"Fijo\",\"固定\":\"Fijo\",\"Fijo\":\"Fijo\",\"Progressive\":\"Progresivo\",\"渐进\":\"Progresivo\",\"漸進\":\"Progresivo\",\"Progresivo\":\"Progresivo\",\"Strict\":\"Estricto\",\"严格\":\"Estricto\",\"嚴格\":\"Estricto\",\"Estricto\":\"Estricto\",\"Fuzzy\":\"Aproximado\",\"宽松\":\"Aproximado\",\"寬鬆\":\"Aproximado\",\"Aproximado\":\"Aproximado\",\"Momentary\":\"Momentáneo\",\"按住播放\":\"Momentáneo\",\"Momentáneo\":\"Momentáneo\",\"Trigger\":\"Disparo\",\"触发\":\"Disparo\",\"觸發\":\"Disparo\",\"Disparo\":\"Disparo\",\"Reloop\":\"Reloop\",\"重新循环\":\"Reloop\",\"重新循環\":\"Reloop\",\"Disable\":\"Desactivar\",\"停用\":\"Desactivar\",\"Desactivar\":\"Desactivar\",\"Enable\":\"Activar\",\"仅激活\":\"Activar\",\"僅啟用\":\"Activar\",\"Activar\":\"Activar\",\"Filename\":\"Nombre de archivo\",\"文件名\":\"Nombre de archivo\",\"檔案名稱\":\"Nombre de archivo\",\"Nombre de archivo\":\"Nombre de archivo\",\"Metadata\":\"Metadatos\",\"内嵌标签\":\"Metadatos\",\"內嵌標籤\":\"Metadatos\",\"Metadatos\":\"Metadatos\",\"Static\":\"Estático\",\"静态\":\"Estático\",\"靜態\":\"Estático\",\"Estático\":\"Estático\",\"Dynamic\":\"Dinámico\",\"动态\":\"Dinámico\",\"動態\":\"Dinámico\",\"Dinámico\":\"Dinámico\",\"Beat Phase\":\"Fase del beat\",\"节拍相位\":\"Fase del beat\",\"節拍相位\":\"Fase del beat\",\"Fase del beat\":\"Fase del beat\",\"Beat Keeper\":\"Beat Keeper\",\"四拍指示\":\"Beat Keeper\",\"Half\":\"Mitad\",\"半幅\":\"Mitad\",\"Mitad\":\"Mitad\",\"Full\":\"Completo\",\"全幅\":\"Completo\",\"Completo\":\"Completo\",\"Long Press\":\"Pulsación larga\",\"长按\":\"Pulsación larga\",\"長按\":\"Pulsación larga\",\"Pulsación larga\":\"Pulsación larga\",\"Sharps\":\"Sostenidos\",\"升号 (♯)\":\"Sostenidos\",\"升記號 (♯)\":\"Sostenidos\",\"Sostenidos\":\"Sostenidos\",\"Flats\":\"Bemoles\",\"降号 (♭)\":\"Bemoles\",\"降記號 (♭)\":\"Bemoles\",\"Bemoles\":\"Bemoles\",\"Match\":\"Match\",\"完全相同\":\"Match\",\"Compatible\":\"Compatible\",\"兼容调性\":\"Compatible\",\"相容調性\":\"Compatible\",\"Smart\":\"Inteligente\",\"智能\":\"Inteligente\",\"智慧\":\"Inteligente\",\"Inteligente\":\"Inteligente\",\"15m\":\"15 min\",\"15 分钟\":\"15 min\",\"15 分鐘\":\"15 min\",\"15 min\":\"15 min\",\"30m\":\"30 min\",\"30 分钟\":\"30 min\",\"30 分鐘\":\"30 min\",\"30 min\":\"30 min\",\"60m\":\"60 min\",\"60 分钟\":\"60 min\",\"60 分鐘\":\"60 min\",\"60 min\":\"60 min\",\"MPCe LED Bloom\":\"MPCe LED Bloom\",\"MPCe 打击垫光晕\":\"MPCe LED Bloom\",\"MPCe 打擊墊光暈\":\"MPCe LED Bloom\",\"Remove Stems Support\":\"Quitar soporte de Stems\",\"移除 Stems 分轨组件\":\"Quitar soporte de Stems\",\"移除 Stems 分軌組件\":\"Quitar soporte de Stems\",\"Quitar soporte de Stems\":\"Quitar soporte de Stems\",\"Download Stems Support\":\"Descargar soporte de Stems\",\"下载 Stems 分轨组件\":\"Descargar soporte de Stems\",\"下載 Stems 分軌組件\":\"Descargar soporte de Stems\",\"Descargar soporte de Stems\":\"Descargar soporte de Stems\",\"Remove\":\"Quitar\",\"移除\":\"Quitar\",\"Quitar\":\"Quitar\",\"Download\":\"Descargar\",\"下载\":\"Descargar\",\"下載\":\"Descargar\",\"Descargar\":\"Descargar\",\"Main\":\"Master\",\"主输出\":\"Master\",\"主輸出\":\"Master\",\"Master\":\"Master\",\"Channel\":\"Canal\",\"Canal\":\"Canal\",\"Playlist Deck Crossfade Time\":\"Tiempo de crossfade del Playlist Deck\",\"歌单混音过渡时间\":\"Tiempo de crossfade del Playlist Deck\",\"歌單混音過渡時間\":\"Tiempo de crossfade del Playlist Deck\",\"Tiempo de crossfade del Playlist Deck\":\"Tiempo de crossfade del Playlist Deck\",\"Isolate\":\"Aislar\",\"隔离 (ISO)\":\"Aislar\",\"隔離 (ISO)\":\"Aislar\",\"Aislar\":\"Aislar\",\"Invert\":\"Invertir\",\"左右反转\":\"Invertir\",\"左右反轉\":\"Invertir\",\"Invertir\":\"Invertir\",\"Kill\":\"Kill\",\"完全静音\":\"Kill\",\"完全靜音\":\"Kill\",\"Bleed\":\"Bleed\",\"保留直通\":\"Bleed\",\"Fader Echo Beats\":\"Beats de Fader Echo\",\"推子回音拍数\":\"Beats de Fader Echo\",\"推桿回音拍數\":\"Beats de Fader Echo\",\"Beats de Fader Echo\":\"Beats de Fader Echo\",\"Fader Echo Feedback\":\"Realimentación de Fader Echo\",\"推子回音反馈\":\"Realimentación de Fader Echo\",\"推桿回音回授\":\"Realimentación de Fader Echo\",\"Realimentación de Fader Echo\":\"Realimentación de Fader Echo\",\"Default\":\"Predeterminado\",\"Predeterminado\":\"Predeterminado\",\"Recall\":\"Recuperar\",\"保持设置\":\"Recuperar\",\"保留設定\":\"Recuperar\",\"Recuperar\":\"Recuperar\",\"Fast\":\"Rápido\",\"Rápido\":\"Rápido\",\"Mic Attenuation\":\"Atenuación del mic\",\"麦克风衰减\":\"Atenuación del mic\",\"麥克風衰減\":\"Atenuación del mic\",\"Atenuación del mic\":\"Atenuación del mic\",\"Mic 1 Attenuation\":\"Atenuación del mic 1\",\"麦克风 1 衰减\":\"Atenuación del mic 1\",\"麥克風 1 衰減\":\"Atenuación del mic 1\",\"Atenuación del mic 1\":\"Atenuación del mic 1\",\"Mic 2 Attenuation\":\"Atenuación del mic 2\",\"麦克风 2 衰减\":\"Atenuación del mic 2\",\"麥克風 2 衰減\":\"Atenuación del mic 2\",\"Atenuación del mic 2\":\"Atenuación del mic 2\",\"Gate Threshold\":\"Umbral de puerta\",\"噪声门阈值\":\"Umbral de puerta\",\"噪音門閾值\":\"Umbral de puerta\",\"Umbral de puerta\":\"Umbral de puerta\",\"Mic 1 Gate Threshold\":\"Umbral de puerta del mic 1\",\"麦克风 1 噪声门阈值\":\"Umbral de puerta del mic 1\",\"麥克風 1 噪音門閾值\":\"Umbral de puerta del mic 1\",\"Umbral de puerta del mic 1\":\"Umbral de puerta del mic 1\",\"Mic 2 Gate Threshold\":\"Umbral de puerta del mic 2\",\"麦克风 2 噪声门阈值\":\"Umbral de puerta del mic 2\",\"麥克風 2 噪音門閾值\":\"Umbral de puerta del mic 2\",\"Umbral de puerta del mic 2\":\"Umbral de puerta del mic 2\",\"Talkover Threshold\":\"Umbral de Talkover\",\"Talkover 触发阈值\":\"Umbral de Talkover\",\"Talkover 觸發閾值\":\"Umbral de Talkover\",\"Umbral de Talkover\":\"Umbral de Talkover\",\"Mic 1 Talkover Threshold\":\"Umbral de Talkover del mic 1\",\"麦克风 1 Talkover 阈值\":\"Umbral de Talkover del mic 1\",\"麥克風 1 Talkover 閾值\":\"Umbral de Talkover del mic 1\",\"Umbral de Talkover del mic 1\":\"Umbral de Talkover del mic 1\",\"Mic 2 Talkover Threshold\":\"Umbral de Talkover del mic 2\",\"麦克风 2 Talkover 阈值\":\"Umbral de Talkover del mic 2\",\"麥克風 2 Talkover 閾值\":\"Umbral de Talkover del mic 2\",\"Umbral de Talkover del mic 2\":\"Umbral de Talkover del mic 2\",\"Mic 1 EQ\":\"EQ del mic 1\",\"麦克风 1 均衡器\":\"EQ del mic 1\",\"麥克風 1 等化器\":\"EQ del mic 1\",\"EQ del mic 1\":\"EQ del mic 1\",\"Mic 2 EQ\":\"EQ del mic 2\",\"麦克风 2 均衡器\":\"EQ del mic 2\",\"麥克風 2 等化器\":\"EQ del mic 2\",\"EQ del mic 2\":\"EQ del mic 2\",\"EQ\":\"EQ\",\"均衡器 (EQ)\":\"EQ\",\"等化器 (EQ)\":\"EQ\",\"Mic Effects\":\"Efectos de micrófono\",\"麦克风效果组\":\"Efectos de micrófono\",\"麥克風效果組\":\"Efectos de micrófono\",\"Efectos de micrófono\":\"Efectos de micrófono\",\"Mic FX\":\"FX de micrófono\",\"麦克风效果\":\"FX de micrófono\",\"麥克風效果\":\"FX de micrófono\",\"FX de micrófono\":\"FX de micrófono\",\"Mic FX Amount\":\"Cantidad de FX de micrófono\",\"麦克风效果量\":\"Cantidad de FX de micrófono\",\"麥克風效果量\":\"Cantidad de FX de micrófono\",\"Cantidad de FX de micrófono\":\"Cantidad de FX de micrófono\",\"Mic FX Select\":\"Selección de FX de micrófono\",\"麦克风效果选择\":\"Selección de FX de micrófono\",\"麥克風效果選擇\":\"Selección de FX de micrófono\",\"Selección de FX de micrófono\":\"Selección de FX de micrófono\",\"Echo Feedback\":\"Realimentación del eco\",\"Echo 反馈\":\"Realimentación del eco\",\"Echo 回授\":\"Realimentación del eco\",\"Realimentación del eco\":\"Realimentación del eco\",\"Echo Speed\":\"Velocidad del eco\",\"Echo 速度\":\"Velocidad del eco\",\"Velocidad del eco\":\"Velocidad del eco\",\"Speakers\":\"Altavoces\",\"主音箱\":\"Altavoces\",\"主喇叭\":\"Altavoces\",\"Altavoces\":\"Altavoces\",\"Booth\":\"Cabina\",\"监听音箱\":\"Cabina\",\"監聽喇叭\":\"Cabina\",\"Cabina\":\"Cabina\",\"Headphones\":\"Auriculares\",\"耳机\":\"Auriculares\",\"耳機\":\"Auriculares\",\"Auriculares\":\"Auriculares\",\"Zone\":\"Zona\",\"副区\":\"Zona\",\"副區\":\"Zona\",\"Zona\":\"Zona\",\"Thru\":\"Thru\",\"直通\":\"Thru\",\"Left\":\"Izquierda\",\"左\":\"Izquierda\",\"Izquierda\":\"Izquierda\",\"Right\":\"Derecha\",\"右\":\"Derecha\",\"Derecha\":\"Derecha\",\"Pre-Fader\":\"Pre-fader\",\"推子前\":\"Pre-fader\",\"推桿前\":\"Pre-fader\",\"Pre-fader\":\"Pre-fader\",\"Post-Fader\":\"Post-fader\",\"推子后\":\"Post-fader\",\"推桿後\":\"Post-fader\",\"Post-fader\":\"Post-fader\",\"Ableton Link Offset\":\"Desfase de Ableton Link\",\"Ableton Link 延迟补偿\":\"Desfase de Ableton Link\",\"Ableton Link 延遲補償\":\"Desfase de Ableton Link\",\"Desfase de Ableton Link\":\"Desfase de Ableton Link\",\"Connected\":\"Conectado\",\"已连接\":\"Conectado\",\"已連線\":\"Conectado\",\"Conectado\":\"Conectado\",\"Not Connected\":\"No conectado\",\"未连接\":\"No conectado\",\"未連線\":\"No conectado\",\"No conectado\":\"No conectado\",\"No Internet Connection\":\"Sin conexión a internet\",\"无互联网连接\":\"Sin conexión a internet\",\"無網際網路連線\":\"Sin conexión a internet\",\"Sin conexión a internet\":\"Sin conexión a internet\",\"No internet connection\":\"Sin conexión a internet\",\"Strength\":\"Intensidad\",\"信号强度\":\"Intensidad\",\"訊號強度\":\"Intensidad\",\"Intensidad\":\"Intensidad\",\"IP Version 4 Address\":\"Dirección IPv4\",\"IPv4 地址\":\"Dirección IPv4\",\"IPv4 位址\":\"Dirección IPv4\",\"Dirección IPv4\":\"Dirección IPv4\",\"Login Credentials\":\"Credenciales de inicio de sesión\",\"登录凭据\":\"Credenciales de inicio de sesión\",\"登入憑證\":\"Credenciales de inicio de sesión\",\"Credenciales de inicio de sesión\":\"Credenciales de inicio de sesión\",\"Forget\":\"Olvidar\",\"忘记\":\"Olvidar\",\"忘記\":\"Olvidar\",\"Olvidar\":\"Olvidar\",\"Preferred Networks\":\"Redes preferidas\",\"首选网络\":\"Redes preferidas\",\"慣用網路\":\"Redes preferidas\",\"Redes preferidas\":\"Redes preferidas\",\"Available Networks\":\"Redes disponibles\",\"可用网络\":\"Redes disponibles\",\"可用網路\":\"Redes disponibles\",\"Redes disponibles\":\"Redes disponibles\",\"Searching for wireless networks\":\"Buscando redes inalámbricas\",\"正在搜索无线网络\":\"Buscando redes inalámbricas\",\"正在搜尋無線網路\":\"Buscando redes inalámbricas\",\"Buscando redes inalámbricas\":\"Buscando redes inalámbricas\",\"Wi-Fi is currently disabled.<br />To see available networks, first enable Wi-Fi.\":\"El Wi-Fi está desactivado.<br />Para ver las redes disponibles, activa primero el Wi-Fi.\",\"Wi-Fi 当前已关闭。<br />请先开启 Wi-Fi 以查看可用网络。\":\"El Wi-Fi está desactivado.<br />Para ver las redes disponibles, activa primero el Wi-Fi.\",\"Wi-Fi 目前已關閉。<br />請先開啟 Wi-Fi 以查看可用網路。\":\"El Wi-Fi está desactivado.<br />Para ver las redes disponibles, activa primero el Wi-Fi.\",\"El Wi-Fi está desactivado.<br />Para ver las redes disponibles, activa primero el Wi-Fi.\":\"El Wi-Fi está desactivado.<br />Para ver las redes disponibles, activa primero el Wi-Fi.\",\"Ensure you are connected to Wi-Fi to receive the latest updates and features\":\"Conéctate al Wi-Fi para recibir las últimas actualizaciones y funciones\",\"请连接 Wi-Fi 以获取最新更新与功能\":\"Conéctate al Wi-Fi para recibir las últimas actualizaciones y funciones\",\"請連線至 Wi-Fi 以取得最新更新與功能\":\"Conéctate al Wi-Fi para recibir las últimas actualizaciones y funciones\",\"Conéctate al Wi-Fi para recibir las últimas actualizaciones y funciones\":\"Conéctate al Wi-Fi para recibir las últimas actualizaciones y funciones\",\"Failed to connect to Wi-Fi network.\":\"No se pudo conectar a la red Wi-Fi.\",\"连接 Wi-Fi 网络失败。\":\"No se pudo conectar a la red Wi-Fi.\",\"連線至 Wi-Fi 網路失敗。\":\"No se pudo conectar a la red Wi-Fi.\",\"No se pudo conectar a la red Wi-Fi.\":\"No se pudo conectar a la red Wi-Fi.\",\"Password was not accepted.\":\"La contraseña no es correcta.\",\"密码不正确。\":\"La contraseña no es correcta.\",\"密碼不正確。\":\"La contraseña no es correcta.\",\"La contraseña no es correcta.\":\"La contraseña no es correcta.\",\"Lost connection to Wi-Fi network.\":\"Se ha perdido la conexión con la red Wi-Fi.\",\"Wi-Fi 网络连接已断开。\":\"Se ha perdido la conexión con la red Wi-Fi.\",\"Wi-Fi 網路連線已中斷。\":\"Se ha perdido la conexión con la red Wi-Fi.\",\"Se ha perdido la conexión con la red Wi-Fi.\":\"Se ha perdido la conexión con la red Wi-Fi.\",\"Paired Player\":\"Reproductor emparejado\",\"双碟机配对\":\"Reproductor emparejado\",\"雙碟機配對\":\"Reproductor emparejado\",\"Reproductor emparejado\":\"Reproductor emparejado\",\"Paired Player: this player's active layer and the other player's active deck, one lane each\":\"Reproductor emparejado: la capa activa de este reproductor y el deck activo del otro, una franja cada uno\",\"双碟机配对：本机当前 Layer 与另一台碟机的当前轨各占一条波形\":\"Reproductor emparejado: la capa activa de este reproductor y el deck activo del otro, una franja cada uno\",\"雙碟機配對：本機目前 Layer 與另一台碟機的目前軌各佔一條波形\":\"Reproductor emparejado: la capa activa de este reproductor y el deck activo del otro, una franja cada uno\",\"Reproductor emparejado: la capa activa de este reproductor y el deck activo del otro, una franja cada uno\":\"Reproductor emparejado: la capa activa de este reproductor y el deck activo del otro, una franja cada uno\",\"Paired Player needs 4-Deck Role Auto, 1+3, 2+4, 1 or 2\":\"Reproductor emparejado necesita Rol de 4 decks en Automático, 1+3, 2+4, 1 o 2\",\"双碟机配对需要四轨角色为自动、1+3、2+4、1 或 2\":\"Reproductor emparejado necesita Rol de 4 decks en Automático, 1+3, 2+4, 1 o 2\",\"雙碟機配對需要四軌角色為自動、1+3、2+4、1 或 2\":\"Reproductor emparejado necesita Rol de 4 decks en Automático, 1+3, 2+4, 1 o 2\",\"Reproductor emparejado necesita Rol de 4 decks en Automático, 1+3, 2+4, 1 o 2\":\"Reproductor emparejado necesita Rol de 4 decks en Automático, 1+3, 2+4, 1 o 2\",\"No paired player\":\"Sin reproductor emparejado\",\"未连接配对碟机\":\"Sin reproductor emparejado\",\"未連接配對碟機\":\"Sin reproductor emparejado\",\"Sin reproductor emparejado\":\"Sin reproductor emparejado\",\"Linked View\":\"Vista vinculada\",\"联机视图\":\"Vista vinculada\",\"聯機視圖\":\"Vista vinculada\",\"Vista vinculada\":\"Vista vinculada\",\"Single / Dual layer: Shift + Layer, or Layout > PERFORMANCE LAYOUT > Deck Layout\":\"Simple / Doble: Shift + Layer, o Disposición > DISPOSICIÓN DE ACTUACIÓN > Disposición de decks\",\"单层 / 双层：Shift + Layer，或 布局 > 演出布局 > 碟机排列\":\"Simple / Doble: Shift + Layer, o Disposición > DISPOSICIÓN DE ACTUACIÓN > Disposición de decks\",\"單層 / 雙層：Shift + Layer，或 版面 > 演出配置 > 碟機排列\":\"Simple / Doble: Shift + Layer, o Disposición > DISPOSICIÓN DE ACTUACIÓN > Disposición de decks\",\"Simple / Doble: Shift + Layer, o Disposición > DISPOSICIÓN DE ACTUACIÓN > Disposición de decks\":\"Simple / Doble: Shift + Layer, o Disposición > DISPOSICIÓN DE ACTUACIÓN > Disposición de decks\",\"Stock\":\"Original\",\"原厂\":\"Original\",\"原廠\":\"Original\",\"Original\":\"Original\",\"Preparing USB…\":\"Preparando el USB…\",\"正在准备 USB…\":\"Preparando el USB…\",\"正在準備 USB…\":\"Preparando el USB…\",\"Preparando el USB…\":\"Preparando el USB…\",\"Loading USB…\":\"Cargando USB…\",\"U盘载入中…\":\"Cargando USB…\",\"隨身碟載入中…\":\"Cargando USB…\",\"Cargando USB…\":\"Cargando USB…\",\"Loading SD card…\":\"Cargando tarjeta SD…\",\"SD 卡载入中…\":\"Cargando tarjeta SD…\",\"SD 卡載入中…\":\"Cargando tarjeta SD…\",\"Cargando tarjeta SD…\":\"Cargando tarjeta SD…\",\"Importing rekordbox library…\":\"Importando la biblioteca de rekordbox…\",\"正在导入 rekordbox 曲库…\":\"Importando la biblioteca de rekordbox…\",\"正在匯入 rekordbox 曲庫…\":\"Importando la biblioteca de rekordbox…\",\"Importando la biblioteca de rekordbox…\":\"Importando la biblioteca de rekordbox…\",\"Opening rekordbox library…\":\"Abriendo la biblioteca de rekordbox…\",\"正在打开 rekordbox 曲库…\":\"Abriendo la biblioteca de rekordbox…\",\"正在開啟 rekordbox 曲庫…\":\"Abriendo la biblioteca de rekordbox…\",\"Abriendo la biblioteca de rekordbox…\":\"Abriendo la biblioteca de rekordbox…\",\"Waiting for other decks to finish…\":\"Esperando a que terminen los otros decks…\",\"正在等待其他碟机完成…\":\"Esperando a que terminen los otros decks…\",\"正在等待其他播放機完成…\":\"Esperando a que terminen los otros decks…\",\"Esperando a que terminen los otros decks…\":\"Esperando a que terminen los otros decks…\",\"USB conversion timed out\":\"Tiempo de espera de carga USB agotado\",\"U盘载入超时\":\"Tiempo de espera de carga USB agotado\",\"隨身碟載入逾時\":\"Tiempo de espera de carga USB agotado\",\"Tiempo de espera de carga USB agotado\":\"Tiempo de espera de carga USB agotado\",\"USB conversion failed\":\"Error al cargar el USB\",\"U盘载入失败\":\"Error al cargar el USB\",\"隨身碟載入失敗\":\"Error al cargar el USB\",\"Error al cargar el USB\":\"Error al cargar el USB\",\"SD card conversion timed out\":\"Tiempo de espera de carga de tarjeta SD agotado\",\"SD 卡载入超时\":\"Tiempo de espera de carga de tarjeta SD agotado\",\"SD 卡載入逾時\":\"Tiempo de espera de carga de tarjeta SD agotado\",\"Tiempo de espera de carga de tarjeta SD agotado\":\"Tiempo de espera de carga de tarjeta SD agotado\",\"SD card conversion failed\":\"Error al cargar la tarjeta SD\",\"SD 卡载入失败\":\"Error al cargar la tarjeta SD\",\"SD 卡載入失敗\":\"Error al cargar la tarjeta SD\",\"Error al cargar la tarjeta SD\":\"Error al cargar la tarjeta SD\",\"Output Source\":\"Fuente de salida\",\"输出来源\":\"Fuente de salida\",\"輸出來源\":\"Fuente de salida\",\"Fuente de salida\":\"Fuente de salida\",\"Settings copy\":\"Copia de ajustes\",\"复制设置\":\"Copiar ajustes\",\"複製設定\":\"Copiar ajustes\",\"Copia de ajustes\":\"Copia de ajustes\",\"Copy settings from another deck\":\"Copiar ajustes de otro deck\",\"从另一台设备复制设置\":\"Copiar ajustes de otro deck\",\"從另一台裝置複製設定\":\"Copiar ajustes de otro deck\",\"Copiar ajustes de otro deck\":\"Copiar ajustes de otro deck\",\"Select a deck\":\"Selecciona un deck\",\"选择设备\":\"Selecciona un deck\",\"選擇裝置\":\"Selecciona un deck\",\"Selecciona un deck\":\"Selecciona un deck\",\"Copy settings\":\"Copiar ajustes\",\"Copiar ajustes\":\"Copiar ajustes\",\"Undo last copy\":\"Deshacer última copia\",\"撤销上次复制\":\"Deshacer última copia\",\"復原上次複製\":\"Deshacer última copia\",\"Deshacer última copia\":\"Deshacer última copia\",\"Stock preferences\":\"Preferencias de fábrica\",\"原厂偏好设置\":\"Preferencias de fábrica\",\"原廠偏好設定\":\"Preferencias de fábrica\",\"Preferencias de fábrica\":\"Preferencias de fábrica\",\"EngineX settings\":\"Ajustes de EngineX\",\"EngineX 设置\":\"Ajustes de EngineX\",\"EngineX 設定\":\"Ajustes de EngineX\",\"Ajustes de EngineX\":\"Ajustes de EngineX\",\"Skipped settings\":\"Ajustes omitidos\",\"已跳过的设置\":\"Ajustes omitidos\",\"已略過的設定\":\"Ajustes omitidos\",\"Ajustes omitidos\":\"Ajustes omitidos\",\"Engine will restart and playback will stop.\":\"Engine se reiniciará y la reproducción se detendrá.\",\"Engine 将重启，播放会停止。\":\"Engine se reiniciará y la reproducción se detendrá.\",\"Engine 將重新啟動，播放會停止。\":\"Engine se reiniciará y la reproducción se detendrá.\",\"Engine se reiniciará y la reproducción se detendrá.\":\"Engine se reiniciará y la reproducción se detendrá.\",\"Player number, role, colours and identity stay on this deck.\":\"El número de reproductor, rol, colores e identidad se mantienen en este deck.\",\"保留本机的碟机编号、角色、颜色和身份信息。\":\"El número de reproductor, rol, colores e identidad se mantienen en este deck.\",\"保留本機的碟機編號、角色、顏色與身分資訊。\":\"El número de reproductor, rol, colores e identidad se mantienen en este deck.\",\"El número de reproductor, rol, colores e identidad se mantienen en este deck.\":\"El número de reproductor, rol, colores e identidad se mantienen en este deck.\",\"Allow settings copy?\":\"¿Permitir copia de ajustes?\",\"允许复制设置？\":\"¿Permitir copia de ajustes?\",\"允許複製設定？\":\"¿Permitir copia de ajustes?\",\"¿Permitir copia de ajustes?\":\"¿Permitir copia de ajustes?\",\"Allow this deck to read your preferences once?\":\"¿Permitir que este deck lea tus preferencias una vez?\",\"允许这台设备读取一次偏好设置？\":\"¿Permitir que este deck lea tus preferencias una vez?\",\"允許這台裝置讀取一次偏好設定？\":\"¿Permitir que este deck lea tus preferencias una vez?\",\"¿Permitir que este deck lea tus preferencias una vez?\":\"¿Permitir que este deck lea tus preferencias una vez?\",\"Approve the request on the source deck\":\"Aprueba la solicitud en el deck de origen\",\"请在来源设备上允许此次请求\":\"Aprueba la solicitud en el deck de origen\",\"請在來源裝置上允許此次要求\":\"Aprueba la solicitud en el deck de origen\",\"Aprueba la solicitud en el deck de origen\":\"Aprueba la solicitud en el deck de origen\",\"Pause playback before copying or undoing settings\":\"Pausa la reproducción antes de copiar o deshacer ajustes\",\"请先暂停播放，再复制或撤销设置\":\"pausa la reproducción antes de copiar o deshacer ajustes\",\"請先暫停播放，再複製或復原設定\":\"pausa la reproducción antes de copiar o deshacer ajustes\",\"Pausa la reproducción antes de copiar o deshacer ajustes\":\"Pausa la reproducción antes de copiar o deshacer ajustes\",\"Include EngineX settings\":\"Incluir ajustes de EngineX\",\"包含 EngineX 设置\":\"Incluir ajustes de EngineX\",\"包含 EngineX 設定\":\"Incluir ajustes de EngineX\",\"Incluir ajustes de EngineX\":\"Incluir ajustes de EngineX\",\"Previous settings restored\":\"Ajustes anteriores restaurados\",\"已恢复之前的设置\":\"Ajustes anteriores restaurados\",\"已還原先前的設定\":\"Ajustes anteriores restaurados\",\"Ajustes anteriores restaurados\":\"Ajustes anteriores restaurados\",\"Settings copied\":\"Ajustes copiados\",\"设置已复制\":\"Ajustes copiados\",\"設定已複製\":\"Ajustes copiados\",\"Ajustes copiados\":\"Ajustes copiados\",\"Settings request failed\":\"Error en la solicitud de ajustes\",\"设置请求失败\":\"Error en la solicitud de ajustes\",\"設定要求失敗\":\"Error en la solicitud de ajustes\",\"Error en la solicitud de ajustes\":\"Error en la solicitud de ajustes\",\"Settings request timed out\":\"Tiempo de espera agotado para la solicitud de ajustes\",\"设置请求超时\":\"Tiempo de espera agotado para la solicitud de ajustes\",\"設定要求逾時\":\"Tiempo de espera agotado para la solicitud de ajustes\",\"Tiempo de espera agotado para la solicitud de ajustes\":\"Tiempo de espera agotado para la solicitud de ajustes\",\"Engine did not finish loading the profile\":\"Engine no terminó de cargar el perfil\",\"Engine 未能完成加载设置\":\"Engine no terminó de cargar el perfil\",\"Engine 未能完成載入設定\":\"Engine no terminó de cargar el perfil\",\"Engine no terminó de cargar el perfil\":\"Engine no terminó de cargar el perfil\",\"native preferences are not ready\":\"las preferencias de fábrica no están listas\",\"原厂偏好设置尚未就绪\":\"las preferencias de fábrica no están listas\",\"原廠偏好設定尚未就緒\":\"las preferencias de fábrica no están listas\",\"las preferencias de fábrica no están listas\":\"las preferencias de fábrica no están listas\",\"source is not a discovered EngineX peer\":\"el origen no es un par EngineX detectado\",\"来源设备已离线，请重新选择\":\"el origen no es un par EngineX detectado\",\"來源裝置已離線，請重新選擇\":\"el origen no es un par EngineX detectado\",\"el origen no es un par EngineX detectado\":\"el origen no es un par EngineX detectado\",\"could not reach source deck\":\"no se pudo conectar con el deck de origen\",\"无法连接来源设备\":\"no se pudo conectar con el deck de origen\",\"無法連線至來源裝置\":\"no se pudo conectar con el deck de origen\",\"no se pudo conectar con el deck de origen\":\"no se pudo conectar con el deck de origen\",\"source deck cannot accept this request\":\"el deck de origen no puede aceptar esta solicitud\",\"来源设备暂时无法接受请求\":\"el deck de origen no puede aceptar esta solicitud\",\"來源裝置暫時無法接受要求\":\"el deck de origen no puede aceptar esta solicitud\",\"el deck de origen no puede aceptar esta solicitud\":\"el deck de origen no puede aceptar esta solicitud\",\"settings request expired\":\"la solicitud de ajustes ha caducado\",\"复制设置请求已过期\":\"la solicitud de ajustes ha caducado\",\"複製設定要求已過期\":\"la solicitud de ajustes ha caducado\",\"la solicitud de ajustes ha caducado\":\"la solicitud de ajustes ha caducado\",\"source screen authentication required\":\"se requiere autenticación en la pantalla de origen\",\"来源设备验证未完成，请重试\":\"se requiere autenticación en la pantalla de origen\",\"來源裝置驗證未完成，請重試\":\"se requiere autenticación en la pantalla de origen\",\"se requiere autenticación en la pantalla de origen\":\"se requiere autenticación en la pantalla de origen\",\"no settings copy to undo\":\"no hay copia de ajustes para deshacer\",\"没有可撤销的设置复制\":\"no hay copia de ajustes para deshacer\",\"沒有可復原的設定複製\":\"no hay copia de ajustes para deshacer\",\"no hay copia de ajustes para deshacer\":\"no hay copia de ajustes para deshacer\",\"pause playback before copying or undoing settings\":\"pausa la reproducción antes de copiar o deshacer ajustes\",\"pausa la reproducción antes de copiar o deshacer ajustes\":\"pausa la reproducción antes de copiar o deshacer ajustes\",\"Engine did not accept every preference; restore the previous settings\":\"Engine no aceptó todas las preferencias; restaura los ajustes anteriores\",\"Engine 未接受全部设置，请恢复之前的设置\":\"Engine no aceptó todas las preferencias; restaura los ajustes anteriores\",\"Engine 未接受全部設定，請還原先前的設定\":\"Engine no aceptó todas las preferencias; restaura los ajustes anteriores\",\"Engine no aceptó todas las preferencias; restaura los ajustes anteriores\":\"Engine no aceptó todas las preferencias; restaura los ajustes anteriores\",\"settings import failed; undo restores the previous settings\":\"error al importar ajustes; deshacer restaura los ajustes anteriores\",\"设置导入失败，可撤销以恢复之前的设置\":\"error al importar ajustes; deshacer restaura los ajustes anteriores\",\"設定匯入失敗，可復原以還原先前的設定\":\"error al importar ajustes; deshacer restaura los ajustes anteriores\",\"error al importar ajustes; deshacer restaura los ajustes anteriores\":\"error al importar ajustes; deshacer restaura los ajustes anteriores\",\"select a local USB or SD drive\":\"selecciona una unidad local USB o SD\",\"请选择本机 USB 或 SD 存储设备\":\"selecciona una unidad local USB o SD\",\"請選擇本機 USB 或 SD 儲存裝置\":\"selecciona una unidad local USB o SD\",\"selecciona una unidad local USB o SD\":\"selecciona una unidad local USB o SD\",\"could not read the native drive profile\":\"no se pudo leer el perfil de la unidad nativa\",\"无法读取存储设备上的原厂设置\":\"no se pudo leer el perfil de la unidad nativa\",\"無法讀取儲存裝置上的原廠設定\":\"no se pudo leer el perfil de la unidad nativa\",\"no se pudo leer el perfil de la unidad nativa\":\"no se pudo leer el perfil de la unidad nativa\",\"EngineX profile is missing, invalid or belongs to a different native profile\":\"el perfil de EngineX falta, no es válido o pertenece a otro perfil nativo\",\"EngineX 设置文件缺失、无效或与原厂设置不匹配\":\"el perfil de EngineX falta, no es válido o pertenece a otro perfil nativo\",\"EngineX 設定檔遺失、無效或與原廠設定不符\":\"el perfil de EngineX falta, no es válido o pertenece a otro perfil nativo\",\"el perfil de EngineX falta, no es válido o pertenece a otro perfil nativo\":\"el perfil de EngineX falta, no es válido o pertenece a otro perfil nativo\",\"drive profile changed; review and confirm it again\":\"el perfil de la unidad ha cambiado; revísalo y confírmalo de nuevo\",\"存储设备上的设置已更改，请重新确认\":\"el perfil de la unidad ha cambiado; revísalo y confírmalo de nuevo\",\"儲存裝置上的設定已變更，請重新確認\":\"el perfil de la unidad ha cambiado; revísalo y confírmalo de nuevo\",\"el perfil de la unidad ha cambiado; revísalo y confírmalo de nuevo\":\"el perfil de la unidad ha cambiado; revísalo y confírmalo de nuevo\",\"No Track Loaded\":\"No hay pista cargada\",\"未加载曲目\":\"No hay pista cargada\",\"未載入曲目\":\"No hay pista cargada\",\"No hay pista cargada\":\"No hay pista cargada\",\"Crossfader Calibration\":\"Calibración del crossfader\",\"交叉推子校准\":\"Calibración del crossfader\",\"交叉推桿校準\":\"Calibración del crossfader\",\"Calibración del crossfader\":\"Calibración del crossfader\",\"Slowly and smoothly move the fader from right to left twice. Avoid applying excessive force at either endpoint.\":\"Mueve el fader despacio y con suavidad de derecha a izquierda dos veces. No hagas demasiada fuerza en los extremos.\",\"将推子从右向左缓慢平稳地推动两次，两端不要过度用力。\":\"Mueve el fader despacio y con suavidad de derecha a izquierda dos veces. No hagas demasiada fuerza en los extremos.\",\"將推桿從右向左緩慢平穩地推動兩次，兩端不要過度用力。\":\"Mueve el fader despacio y con suavidad de derecha a izquierda dos veces. No hagas demasiada fuerza en los extremos.\",\"Mueve el fader despacio y con suavidad de derecha a izquierda dos veces. No hagas demasiada fuerza en los extremos.\":\"Mueve el fader despacio y con suavidad de derecha a izquierda dos veces. No hagas demasiada fuerza en los extremos.\",\"Log Out\":\"Cerrar sesión\",\"Cerrar sesión\":\"Cerrar sesión\",\"Account in use\":\"Cuenta en uso\",\"账号正在使用中\":\"Cuenta en uso\",\"帳號使用中\":\"Cuenta en uso\",\"Cuenta en uso\":\"Cuenta en uso\",\"Are you sure you want to discard the recording?\":\"¿Seguro que quieres descartar la grabación?\",\"确定要丢弃这段录音吗？\":\"¿Seguro que quieres descartar la grabación?\",\"確定要捨棄這段錄音嗎？\":\"¿Seguro que quieres descartar la grabación?\",\"¿Seguro que quieres descartar la grabación?\":\"¿Seguro que quieres descartar la grabación?\",\"Artist\":\"Artista\",\"艺人\":\"Artista\",\"藝人\":\"Artista\",\"Artista\":\"Artista\",\"Authorized\":\"Autorizado\",\"已授权\":\"Autorizado\",\"已授權\":\"Autorizado\",\"Autorizado\":\"Autorizado\",\"Authorized For Offline Streaming\":\"Autorizado para streaming sin conexión\",\"已授权离线流媒体\":\"Autorizado para streaming sin conexión\",\"已授權離線串流\":\"Autorizado para streaming sin conexión\",\"Autorizado para streaming sin conexión\":\"Autorizado para streaming sin conexión\",\"CONNECTION LOST. Reconnect to continue playing playlist.\":\"CONEXIÓN PERDIDA. Vuelve a conectar para seguir reproduciendo la lista.\",\"连接已断开。重新连接后可继续播放歌单。\":\"CONEXIÓN PERDIDA. Vuelve a conectar para seguir reproduciendo la lista.\",\"連線已中斷。重新連線後可繼續播放歌單。\":\"CONEXIÓN PERDIDA. Vuelve a conectar para seguir reproduciendo la lista.\",\"CONEXIÓN PERDIDA. Vuelve a conectar para seguir reproduciendo la lista.\":\"CONEXIÓN PERDIDA. Vuelve a conectar para seguir reproduciendo la lista.\",\"CONT.\":\"CONT.\",\"续播\":\"CONT.\",\"續播\":\"CONT.\",\"Checking for update\":\"Buscando actualizaciones\",\"正在检查更新\":\"Buscando actualizaciones\",\"正在檢查更新\":\"Buscando actualizaciones\",\"Buscando actualizaciones\":\"Buscando actualizaciones\",\"Choose your Database\":\"Elige tu base de datos\",\"选择数据库\":\"Elige tu base de datos\",\"選擇資料庫\":\"Elige tu base de datos\",\"Elige tu base de datos\":\"Elige tu base de datos\",\"Connect your Engine profile to your hardware.\":\"Conecta tu perfil de Engine a tu equipo.\",\"将你的 Engine 账号与设备绑定。\":\"Conecta tu perfil de Engine a tu equipo.\",\"將你的 Engine 帳號與裝置綁定。\":\"Conecta tu perfil de Engine a tu equipo.\",\"Conecta tu perfil de Engine a tu equipo.\":\"Conecta tu perfil de Engine a tu equipo.\",\"Current Dropbox database will not be available during the download process.\":\"La base de datos actual de Dropbox no estará disponible durante la descarga.\",\"下载期间当前的 Dropbox 数据库将不可用。\":\"La base de datos actual de Dropbox no estará disponible durante la descarga.\",\"下載期間目前的 Dropbox 資料庫將無法使用。\":\"La base de datos actual de Dropbox no estará disponible durante la descarga.\",\"La base de datos actual de Dropbox no estará disponible durante la descarga.\":\"La base de datos actual de Dropbox no estará disponible durante la descarga.\",\"Delete Anchor\":\"Borrar ancla\",\"删除锚点\":\"Borrar ancla\",\"刪除錨點\":\"Borrar ancla\",\"Borrar ancla\":\"Borrar ancla\",\"Delete local content\":\"Borrar contenido local\",\"删除本地内容\":\"Borrar contenido local\",\"刪除本機內容\":\"Borrar contenido local\",\"Borrar contenido local\":\"Borrar contenido local\",\"Destination\":\"Destino\",\"目标位置\":\"Destino\",\"目標位置\":\"Destino\",\"Destino\":\"Destino\",\"Device Became Inactive\":\"Dispositivo inactivo\",\"设备已变为非活动状态\":\"Dispositivo inactivo\",\"裝置已變為非使用中\":\"Dispositivo inactivo\",\"Dispositivo inactivo\":\"Dispositivo inactivo\",\"Device Type\":\"Tipo de dispositivo\",\"设备类型\":\"Tipo de dispositivo\",\"裝置類型\":\"Tipo de dispositivo\",\"Tipo de dispositivo\":\"Tipo de dispositivo\",\"Downbeat Left\":\"Downbeat a la izquierda\",\"强拍左移\":\"Downbeat a la izquierda\",\"強拍左移\":\"Downbeat a la izquierda\",\"Downbeat a la izquierda\":\"Downbeat a la izquierda\",\"Downbeat Right\":\"Downbeat a la derecha\",\"强拍右移\":\"Downbeat a la derecha\",\"強拍右移\":\"Downbeat a la derecha\",\"Downbeat a la derecha\":\"Downbeat a la derecha\",\"Download completed\":\"Descarga completada\",\"下载完成\":\"Descarga completada\",\"下載完成\":\"Descarga completada\",\"Descarga completada\":\"Descarga completada\",\"Engine DJ Profiles\":\"Perfiles de Engine DJ\",\"Engine DJ 账号\":\"Perfiles de Engine DJ\",\"Engine DJ 帳號\":\"Perfiles de Engine DJ\",\"Perfiles de Engine DJ\":\"Perfiles de Engine DJ\",\"Engine Library unsupported\":\"Biblioteca no compatible\",\"不支持此 Engine 曲库\":\"Biblioteca no compatible\",\"不支援此 Engine 曲庫\":\"Biblioteca no compatible\",\"Biblioteca no compatible\":\"Biblioteca no compatible\",\"Enter the password for '\":\"Introduce la contraseña de '\",\"输入密码：'\":\"Introduce la contraseña de '\",\"輸入密碼：'\":\"Introduce la contraseña de '\",\"Introduce la contraseña de '\":\"Introduce la contraseña de '\",\"Fader FX\":\"FX de fader\",\"推子效果\":\"FX de fader\",\"推桿效果\":\"FX de fader\",\"FX de fader\":\"FX de fader\",\"Firmware version mismatch\":\"Versiones de firmware distintas\",\"固件版本不一致\":\"Versiones de firmware distintas\",\"韌體版本不一致\":\"Versiones de firmware distintas\",\"Versiones de firmware distintas\":\"Versiones de firmware distintas\",\"Follow Lead Deck\":\"Seguir al deck líder\",\"跟随主导碟机\":\"Seguir al deck líder\",\"跟隨主導碟機\":\"Seguir al deck líder\",\"Seguir al deck líder\":\"Seguir al deck líder\",\"Incompatible Format\":\"Formato incompatible\",\"格式不兼容\":\"Formato incompatible\",\"格式不相容\":\"Formato incompatible\",\"Formato incompatible\":\"Formato incompatible\",\"Insert Anchor\":\"Insertar ancla\",\"插入锚点\":\"Insertar ancla\",\"插入錨點\":\"Insertar ancla\",\"Insertar ancla\":\"Insertar ancla\",\"LIBRARY\":\"BIBLIOTECA\",\"BIBLIOTECA\":\"BIBLIOTECA\",\"Loading to Sampler\":\"Cargando en el sampler\",\"正在加载到采样器\":\"Cargando en el sampler\",\"正在載入取樣器\":\"Cargando en el sampler\",\"Cargando en el sampler\":\"Cargando en el sampler\",\"Loading..\":\"Cargando…\",\"加载中…\":\"Cargando…\",\"載入中…\":\"Cargando…\",\"Local Drive\":\"Unidad local\",\"本地磁盘\":\"Unidad local\",\"本機磁碟\":\"Unidad local\",\"Unidad local\":\"Unidad local\",\"Lock\":\"Bloquear\",\"Bloquear\":\"Bloquear\",\"Locked\":\"Bloqueado\",\"已锁定\":\"Bloqueado\",\"已鎖定\":\"Bloqueado\",\"Bloqueado\":\"Bloqueado\",\"Login & Device Registration Successful\":\"Inicio de sesión y registro del dispositivo correctos\",\"登录并注册设备成功\":\"Inicio de sesión y registro del dispositivo correctos\",\"登入並註冊裝置成功\":\"Inicio de sesión y registro del dispositivo correctos\",\"Inicio de sesión y registro del dispositivo correctos\":\"Inicio de sesión y registro del dispositivo correctos\",\"Login Successful\":\"Inicio de sesión correcto\",\"登录成功\":\"Inicio de sesión correcto\",\"登入成功\":\"Inicio de sesión correcto\",\"Inicio de sesión correcto\":\"Inicio de sesión correcto\",\"Match Rules\":\"Reglas de Match\",\"Match 规则\":\"Reglas de Match\",\"Match 規則\":\"Reglas de Match\",\"Reglas de Match\":\"Reglas de Match\",\"Maximizing Recording Volume\":\"Maximizando el volumen de grabación\",\"正在优化录音音量\":\"Maximizando el volumen de grabación\",\"正在最佳化錄音音量\":\"Maximizando el volumen de grabación\",\"Maximizando el volumen de grabación\":\"Maximizando el volumen de grabación\",\"Media not ejected properly. This can corrupt the database. Eject before removing.\":\"El soporte no se expulsó correctamente. Esto puede dañar la base de datos. Expúlsalo antes de retirarlo.\",\"存储设备未正确弹出，可能损坏数据库。请先弹出再拔出。\":\"El soporte no se expulsó correctamente. Esto puede dañar la base de datos. Expúlsalo antes de retirarlo.\",\"儲存裝置未正確退出，可能損壞資料庫。請先退出再拔除。\":\"El soporte no se expulsó correctamente. Esto puede dañar la base de datos. Expúlsalo antes de retirarlo.\",\"El soporte no se expulsó correctamente. Esto puede dañar la base de datos. Expúlsalo antes de retirarlo.\":\"El soporte no se expulsó correctamente. Esto puede dañar la base de datos. Expúlsalo antes de retirarlo.\",\"New UI\":\"Nueva interfaz\",\"新界面\":\"Nueva interfaz\",\"新介面\":\"Nueva interfaz\",\"Nueva interfaz\":\"Nueva interfaz\",\"No Accounts Found\":\"No se encontraron cuentas\",\"未找到账号\":\"No se encontraron cuentas\",\"找不到帳號\":\"No se encontraron cuentas\",\"No se encontraron cuentas\":\"No se encontraron cuentas\",\"No Update Available\":\"No hay actualizaciones\",\"No hay actualizaciones\":\"No hay actualizaciones\",\"No source drive available\":\"No hay unidad de origen\",\"没有可用的来源盘\":\"No hay unidad de origen\",\"沒有可用的來源磁碟\":\"No hay unidad de origen\",\"No hay unidad de origen\":\"No hay unidad de origen\",\"Beatgrid, cue, loop and waveform data will not be saved. Played state will not be shown. To enable these features, connect a compatible drive.\":\"Los datos de beatgrid, cue, loop y forma de onda no se guardarán y no se mostrará el estado de reproducido. Para activar estas funciones, conecta una unidad compatible.\",\"节拍网格、Cue、Loop 和波形数据不会被保存，也不会显示已播放状态。要启用这些功能，请连接兼容的存储设备。\":\"Los datos de beatgrid, cue, loop y forma de onda no se guardarán y no se mostrará el estado de reproducido. Para activar estas funciones, conecta una unidad compatible.\",\"節拍網格、Cue、Loop 和波形資料不會被儲存，也不會顯示已播放狀態。要啟用這些功能，請連接相容的儲存裝置。\":\"Los datos de beatgrid, cue, loop y forma de onda no se guardarán y no se mostrará el estado de reproducido. Para activar estas funciones, conecta una unidad compatible.\",\"Los datos de beatgrid, cue, loop y forma de onda no se guardarán y no se mostrará el estado de reproducido. Para activar estas funciones, conecta una unidad compatible.\":\"Los datos de beatgrid, cue, loop y forma de onda no se guardarán y no se mostrará el estado de reproducido. Para activar estas funciones, conecta una unidad compatible.\",\"Note: Existing streaming/cloud logins will be removed and tracks loaded to deck will be ejected.\":\"Nota: se eliminarán los inicios de sesión de streaming/nube y se expulsarán las pistas cargadas en los decks.\",\"注意：现有的流媒体/云端登录将被移除，已加载到碟机的曲目将被退出。\":\"Nota: se eliminarán los inicios de sesión de streaming/nube y se expulsarán las pistas cargadas en los decks.\",\"注意：現有的串流/雲端登入將被移除，已載入碟機的曲目將被退出。\":\"Nota: se eliminarán los inicios de sesión de streaming/nube y se expulsarán las pistas cargadas en los decks.\",\"Nota: se eliminarán los inicios de sesión de streaming/nube y se expulsarán las pistas cargadas en los decks.\":\"Nota: se eliminarán los inicios de sesión de streaming/nube y se expulsarán las pistas cargadas en los decks.\",\"OK\":\"Aceptar\",\"Offline Device Limit Reached\":\"Límite offline alcanzado\",\"已达到离线设备上限\":\"Límite offline alcanzado\",\"已達離線裝置上限\":\"Límite offline alcanzado\",\"Límite offline alcanzado\":\"Límite offline alcanzado\",\"Offline Library Management\":\"Gestión de la biblioteca sin conexión\",\"离线曲库管理\":\"Gestión de la biblioteca sin conexión\",\"離線曲庫管理\":\"Gestión de la biblioteca sin conexión\",\"Gestión de la biblioteca sin conexión\":\"Gestión de la biblioteca sin conexión\",\"Offline Track Total\":\"Total de pistas sin conexión\",\"离线曲目总数\":\"Total de pistas sin conexión\",\"離線曲目總數\":\"Total de pistas sin conexión\",\"Total de pistas sin conexión\":\"Total de pistas sin conexión\",\"Or visit\":\"O visita\",\"或访问\":\"O visita\",\"或造訪\":\"O visita\",\"O visita\":\"O visita\",\"Or visit \":\"O visita \",\"或访问 \":\"O visita \",\"或造訪 \":\"O visita \",\"O visita \":\"O visita \",\"PLAYER\":\"REPRODUCTOR\",\"REPRODUCTOR\":\"REPRODUCTOR\",\"PLAYER %1\":\"REPRODUCTOR %1\",\"碟机 %1\":\"REPRODUCTOR %1\",\"碟機 %1\":\"REPRODUCTOR %1\",\"REPRODUCTOR %1\":\"REPRODUCTOR %1\",\"POWER LOSS\":\"CORTE DE CORRIENTE\",\"断电\":\"CORTE DE CORRIENTE\",\"斷電\":\"CORTE DE CORRIENTE\",\"CORTE DE CORRIENTE\":\"CORTE DE CORRIENTE\",\"Pause playback to enable\":\"Pausa la reproducción para activarlo\",\"暂停播放后可用\":\"Pausa la reproducción para activarlo\",\"暫停播放後可用\":\"Pausa la reproducción para activarlo\",\"Pausa la reproducción para activarlo\":\"Pausa la reproducción para activarlo\",\"Playback was stopped due to 5 consecutive errors. Please check your connection.\":\"La reproducción se detuvo tras 5 errores seguidos. Comprueba tu conexión.\",\"连续 5 次出错，播放已停止。请检查网络连接。\":\"La reproducción se detuvo tras 5 errores seguidos. Comprueba tu conexión.\",\"連續 5 次出錯，播放已停止。請檢查網路連線。\":\"La reproducción se detuvo tras 5 errores seguidos. Comprueba tu conexión.\",\"La reproducción se detuvo tras 5 errores seguidos. Comprueba tu conexión.\":\"La reproducción se detuvo tras 5 errores seguidos. Comprueba tu conexión.\",\"Players must be set to the same streaming quality to instant double.\":\"Los reproductores deben tener la misma calidad de streaming para usar Instant Double.\",\"碟机需设为相同的流媒体音质才能 Instant Double。\":\"Los reproductores deben tener la misma calidad de streaming para usar Instant Double.\",\"碟機需設為相同的串流音質才能 Instant Double。\":\"Los reproductores deben tener la misma calidad de streaming para usar Instant Double.\",\"Los reproductores deben tener la misma calidad de streaming para usar Instant Double.\":\"Los reproductores deben tener la misma calidad de streaming para usar Instant Double.\",\"Playlist Bank could not be assigned.\":\"No se pudo asignar el Playlist Bank.\",\"无法分配 Playlist Bank。\":\"No se pudo asignar el Playlist Bank.\",\"無法指派 Playlist Bank。\":\"No se pudo asignar el Playlist Bank.\",\"No se pudo asignar el Playlist Bank.\":\"No se pudo asignar el Playlist Bank.\",\"Playlist deck cannot be enabled as recording is in process.\":\"El Playlist Deck no se puede activar mientras se está grabando.\",\"正在录音，无法启用歌单碟机。\":\"El Playlist Deck no se puede activar mientras se está grabando.\",\"正在錄音，無法啟用歌單碟機。\":\"El Playlist Deck no se puede activar mientras se está grabando.\",\"El Playlist Deck no se puede activar mientras se está grabando.\":\"El Playlist Deck no se puede activar mientras se está grabando.\",\"Please ensure your internal drive has been formatted to exFAT\":\"Asegúrate de que la unidad interna esté formateada en exFAT\",\"请确认内置硬盘已格式化为 exFAT\":\"Asegúrate de que la unidad interna esté formateada en exFAT\",\"請確認內建硬碟已格式化為 exFAT\":\"Asegúrate de que la unidad interna esté formateada en exFAT\",\"Asegúrate de que la unidad interna esté formateada en exFAT\":\"Asegúrate de que la unidad interna esté formateada en exFAT\",\"Please reboot to activate.\":\"Reinicia para activarlo.\",\"请重启以启用。\":\"Reinicia para activarlo.\",\"請重新啟動以啟用。\":\"Reinicia para activarlo.\",\"Reinicia para activarlo.\":\"Reinicia para activarlo.\",\"Please shutdown device\":\"Apaga el dispositivo\",\"请关闭设备\":\"Apaga el dispositivo\",\"請關閉裝置\":\"Apaga el dispositivo\",\"Apaga el dispositivo\":\"Apaga el dispositivo\",\"Recording error\":\"Error de grabación\",\"录音出错\":\"Error de grabación\",\"錄音錯誤\":\"Error de grabación\",\"Error de grabación\":\"Error de grabación\",\"Release\":\"Lanzamiento\",\"发行\":\"Lanzamiento\",\"發行\":\"Lanzamiento\",\"Lanzamiento\":\"Lanzamiento\",\"Remove All Tracks\":\"Quitar todas las pistas\",\"移除全部曲目\":\"Quitar todas las pistas\",\"Quitar todas las pistas\":\"Quitar todas las pistas\",\"Remove Offline Tracks\":\"Quitar pistas sin conexión\",\"移除离线曲目\":\"Quitar pistas sin conexión\",\"移除離線曲目\":\"Quitar pistas sin conexión\",\"Quitar pistas sin conexión\":\"Quitar pistas sin conexión\",\"Retry\":\"Reintentar\",\"重试\":\"Reintentar\",\"重試\":\"Reintentar\",\"Reintentar\":\"Reintentar\",\"SAVE TO MY DRIVE\":\"GUARDAR EN MI UNIDAD\",\"保存到我的盘\":\"GUARDAR EN MI UNIDAD\",\"儲存到我的磁碟\":\"GUARDAR EN MI UNIDAD\",\"GUARDAR EN MI UNIDAD\":\"GUARDAR EN MI UNIDAD\",\"SEARCH\":\"BUSCAR\",\"BUSCAR\":\"BUSCAR\",\"SEARCHING\":\"BUSCANDO\",\"搜索中\":\"BUSCANDO\",\"搜尋中\":\"BUSCANDO\",\"BUSCANDO\":\"BUSCANDO\",\"UPDATING\":\"ACTUALIZANDO\",\"更新中\":\"ACTUALIZANDO\",\"ACTUALIZANDO\":\"ACTUALIZANDO\",\"Save as...\":\"Guardar como…\",\"另存为…\":\"Guardar como…\",\"另存為…\":\"Guardar como…\",\"Guardar como…\":\"Guardar como…\",\"Select a Crate or Playlist in browse view and assign it to this playlist deck.\":\"Elige un Crate o una lista en el explorador y asígnalo a este Playlist Deck.\",\"在浏览界面选择一个 Crate 或歌单，并分配给这个歌单碟机。\":\"Elige un Crate o una lista en el explorador y asígnalo a este Playlist Deck.\",\"在瀏覽介面選擇一個 Crate 或歌單，並指派給這個歌單碟機。\":\"Elige un Crate o una lista en el explorador y asígnalo a este Playlist Deck.\",\"Elige un Crate o una lista en el explorador y asígnalo a este Playlist Deck.\":\"Elige un Crate o una lista en el explorador y asígnalo a este Playlist Deck.\",\"Select device to collect saved recordings\":\"Elige el dispositivo donde guardar las grabaciones\",\"选择保存录音的设备\":\"Elige el dispositivo donde guardar las grabaciones\",\"選擇儲存錄音的裝置\":\"Elige el dispositivo donde guardar las grabaciones\",\"Elige el dispositivo donde guardar las grabaciones\":\"Elige el dispositivo donde guardar las grabaciones\",\"Shift Left\":\"Desplazar a la izquierda\",\"左移\":\"Desplazar a la izquierda\",\"Desplazar a la izquierda\":\"Desplazar a la izquierda\",\"Shift Right\":\"Desplazar a la derecha\",\"右移\":\"Desplazar a la derecha\",\"Desplazar a la derecha\":\"Desplazar a la derecha\",\"Skip profile login\":\"Omitir inicio de sesión del perfil\",\"跳过账号登录\":\"Omitir inicio de sesión del perfil\",\"略過帳號登入\":\"Omitir inicio de sesión del perfil\",\"Omitir inicio de sesión del perfil\":\"Omitir inicio de sesión del perfil\",\"Storage Used\":\"Almacenamiento usado\",\"已用空间\":\"Almacenamiento usado\",\"已用空間\":\"Almacenamiento usado\",\"Almacenamiento usado\":\"Almacenamiento usado\",\"Stream Limit Reached\":\"Límite de streams alcanzado\",\"已达到同时播放上限\":\"Límite de streams alcanzado\",\"已達同時播放上限\":\"Límite de streams alcanzado\",\"Límite de streams alcanzado\":\"Límite de streams alcanzado\",\"Streaming quality mismatch\":\"Calidad de streaming distinta\",\"流媒体音质不一致\":\"Calidad de streaming distinta\",\"串流音質不一致\":\"Calidad de streaming distinta\",\"Calidad de streaming distinta\":\"Calidad de streaming distinta\",\"Subscription level insufficient.\":\"Nivel de suscripción insuficiente.\",\"订阅等级不足。\":\"Nivel de suscripción insuficiente.\",\"訂閱等級不足。\":\"Nivel de suscripción insuficiente.\",\"Nivel de suscripción insuficiente.\":\"Nivel de suscripción insuficiente.\",\"Tap Tempo\":\"Tap Tempo\",\"手动打拍测速\":\"Tap Tempo\",\"手動打拍測速\":\"Tap Tempo\",\"The following peripherals did not come online during boot\":\"Los siguientes periféricos no se conectaron durante el arranque\",\"以下外设在启动时未上线\":\"Los siguientes periféricos no se conectaron durante el arranque\",\"以下周邊裝置在開機時未上線\":\"Los siguientes periféricos no se conectaron durante el arranque\",\"Los siguientes periféricos no se conectaron durante el arranque\":\"Los siguientes periféricos no se conectaron durante el arranque\",\"The following track is too long and can not be downloaded.\":\"La siguiente pista es demasiado larga y no se puede descargar.\",\"以下曲目过长，无法下载。\":\"La siguiente pista es demasiado larga y no se puede descargar.\",\"以下曲目過長，無法下載。\":\"La siguiente pista es demasiado larga y no se puede descargar.\",\"La siguiente pista es demasiado larga y no se puede descargar.\":\"La siguiente pista es demasiado larga y no se puede descargar.\",\"The pairing process may require a short wait time after approval.\":\"El emparejamiento puede tardar un poco tras la aprobación.\",\"批准后配对可能需要稍等片刻。\":\"El emparejamiento puede tardar un poco tras la aprobación.\",\"核准後配對可能需要稍等片刻。\":\"El emparejamiento puede tardar un poco tras la aprobación.\",\"El emparejamiento puede tardar un poco tras la aprobación.\":\"El emparejamiento puede tardar un poco tras la aprobación.\",\"The track length for the selected quality is too long.\":\"La pista es demasiado larga para la calidad seleccionada.\",\"所选音质下曲目时长过长。\":\"La pista es demasiado larga para la calidad seleccionada.\",\"所選音質下曲目長度過長。\":\"La pista es demasiado larga para la calidad seleccionada.\",\"La pista es demasiado larga para la calidad seleccionada.\":\"La pista es demasiado larga para la calidad seleccionada.\",\"This type of list or source is not supported for use with Playlist Bank.\":\"Este tipo de lista u origen no se puede usar con Playlist Bank.\",\"Playlist Bank 不支持此类列表或来源。\":\"Este tipo de lista u origen no se puede usar con Playlist Bank.\",\"Playlist Bank 不支援此類清單或來源。\":\"Este tipo de lista u origen no se puede usar con Playlist Bank.\",\"Este tipo de lista u origen no se puede usar con Playlist Bank.\":\"Este tipo de lista u origen no se puede usar con Playlist Bank.\",\"To reduce search time, please select only fields in which you wish to search.\":\"Para buscar más rápido, elige solo los campos en los que quieras buscar.\",\"为缩短搜索时间，请只勾选需要搜索的字段。\":\"Para buscar más rápido, elige solo los campos en los que quieras buscar.\",\"為縮短搜尋時間，請只勾選需要搜尋的欄位。\":\"Para buscar más rápido, elige solo los campos en los que quieras buscar.\",\"Para buscar más rápido, elige solo los campos en los que quieras buscar.\":\"Para buscar más rápido, elige solo los campos en los que quieras buscar.\",\"To start playback, press play on deck.\":\"Para empezar, pulsa play en el deck.\",\"按碟机上的播放键开始播放。\":\"Para empezar, pulsa play en el deck.\",\"按碟機上的播放鍵開始播放。\":\"Para empezar, pulsa play en el deck.\",\"Para empezar, pulsa play en el deck.\":\"Para empezar, pulsa play en el deck.\",\"Touch and hold the Engine DJ logo to turn on\":\"Mantén pulsado el logo de Engine DJ para encender\",\"长按 Engine DJ 标志开机\":\"Mantén pulsado el logo de Engine DJ para encender\",\"長按 Engine DJ 標誌開機\":\"Mantén pulsado el logo de Engine DJ para encender\",\"Mantén pulsado el logo de Engine DJ para encender\":\"Mantén pulsado el logo de Engine DJ para encender\",\"Track Too Long\":\"Pista demasiado larga\",\"曲目过长\":\"Pista demasiado larga\",\"曲目過長\":\"Pista demasiado larga\",\"Pista demasiado larga\":\"Pista demasiado larga\",\"Tracks may be hidden by Match\":\"Match puede estar ocultando pistas\",\"部分曲目可能被 Match 隐藏\":\"Match puede estar ocultando pistas\",\"部分曲目可能被 Match 隱藏\":\"Match puede estar ocultando pistas\",\"Match puede estar ocultando pistas\":\"Match puede estar ocultando pistas\",\"Update To Latest Database\":\"Actualizar a la última base de datos\",\"更新到最新数据库\":\"Actualizar a la última base de datos\",\"更新到最新資料庫\":\"Actualizar a la última base de datos\",\"Actualizar a la última base de datos\":\"Actualizar a la última base de datos\",\"Using a web browser on your mobile device or computer, please go to:\":\"Desde el navegador de tu móvil u ordenador, ve a:\",\"请在手机或电脑的浏览器中打开：\":\"Desde el navegador de tu móvil u ordenador, ve a:\",\"請在手機或電腦的瀏覽器中開啟：\":\"Desde el navegador de tu móvil u ordenador, ve a:\",\"Desde el navegador de tu móvil u ordenador, ve a:\":\"Desde el navegador de tu móvil u ordenador, ve a:\",\"Visit\":\"Visita\",\"访问\":\"Visita\",\"造訪\":\"Visita\",\"Visita\":\"Visita\",\"WAITING FOR \":\"ESPERANDO A \",\"等待 \":\"ESPERANDO A \",\"ESPERANDO A \":\"ESPERANDO A \",\"Warning\":\"Aviso\",\"警告\":\"Aviso\",\"Aviso\":\"Aviso\",\"Welcome to Engine DJ\":\"Te damos la bienvenida a Engine DJ\",\"欢迎使用 Engine DJ\":\"Te damos la bienvenida a Engine DJ\",\"歡迎使用 Engine DJ\":\"Te damos la bienvenida a Engine DJ\",\"Te damos la bienvenida a Engine DJ\":\"Te damos la bienvenida a Engine DJ\",\"Would you like to stop the current download to load this new track?\":\"¿Quieres detener la descarga actual para cargar esta pista nueva?\",\"要停止当前下载并加载这首新曲目吗？\":\"¿Quieres detener la descarga actual para cargar esta pista nueva?\",\"要停止目前下載並載入這首新曲目嗎？\":\"¿Quieres detener la descarga actual para cargar esta pista nueva?\",\"¿Quieres detener la descarga actual para cargar esta pista nueva?\":\"¿Quieres detener la descarga actual para cargar esta pista nueva?\",\"Your recording was saved to the destination\":\"Tu grabación se ha guardado en el destino\",\"录音已保存到目标位置\":\"Tu grabación se ha guardado en el destino\",\"錄音已儲存到目標位置\":\"Tu grabación se ha guardado en el destino\",\"Tu grabación se ha guardado en el destino\":\"Tu grabación se ha guardado en el destino\",\"and use the code below to activate this device.\":\"e introduce el código de abajo para activar este dispositivo.\",\"并输入下面的代码激活这台设备。\":\"e introduce el código de abajo para activar este dispositivo.\",\"並輸入下方的代碼啟用這台裝置。\":\"e introduce el código de abajo para activar este dispositivo.\",\"e introduce el código de abajo para activar este dispositivo.\":\"e introduce el código de abajo para activar este dispositivo.\",\"High-speed SD card\":\"Tarjeta SD de alta velocidad\",\"高速 SD 卡模式\":\"Tarjeta SD de alta velocidad\",\"Tarjeta SD de alta velocidad\":\"Tarjeta SD de alta velocidad\",\"Experimental: faster SD card reading (about 2x). Turn off if the SD card is not recognised.\":\"Experimental: lectura más rápida de tarjetas SD (aprox. 2x). Desactívalo si no se reconoce la tarjeta SD.\",\"实验性：加快 SD 卡读取速度（约 2 倍）。若无法识别 SD 卡请关闭。\":\"Experimental: lectura más rápida de tarjetas SD (aprox. 2x). Desactívalo si no se reconoce la tarjeta SD.\",\"實驗性：加快 SD 卡讀取速度（約 2 倍）。若無法辨識 SD 卡請關閉。\":\"Experimental: lectura más rápida de tarjetas SD (aprox. 2x). Desactívalo si no se reconoce la tarjeta SD.\",\"Experimental: lectura más rápida de tarjetas SD (aprox. 2x). Desactívalo si no se reconoce la tarjeta SD.\":\"Experimental: lectura más rápida de tarjetas SD (aprox. 2x). Desactívalo si no se reconoce la tarjeta SD.\",\"Applies at next start or SD insert\":\"Se aplicará al próximo inicio o al insertar la tarjeta SD\",\"将在下次启动或重新插入 SD 卡时生效\":\"Se aplicará al próximo inicio o al insertar la tarjeta SD\",\"將在下次啟動或重新插入 SD 卡時生效\":\"Se aplicará al próximo inicio o al insertar la tarjeta SD\",\"Se aplicará al próximo inicio o al insertar la tarjeta SD\":\"Se aplicará al próximo inicio o al insertar la tarjeta SD\",\"Remote access\":\"Acceso remoto\",\"远程访问\":\"Acceso remoto\",\"遠端存取\":\"Acceso remoto\",\"Acceso remoto\":\"Acceso remoto\",\"Scan to open the console\":\"Escanea para abrir la consola\",\"扫码打开控制台\":\"Escanea para abrir la consola\",\"掃碼開啟控制台\":\"Escanea para abrir la consola\",\"Escanea para abrir la consola\":\"Escanea para abrir la consola\",\"Scan the QR code at the bottom of About / Update to open the console\":\"Escanea el código QR al final de Acerca de / Actualizar para abrir la consola\",\"可在「关于 / 更新」最下方扫码进入控制台\":\"Escanea el código QR al final de Acerca de / Actualizar para abrir la consola\",\"可在「關於 / 更新」最下方掃碼進入控制台\":\"Escanea el código QR al final de Acerca de / Actualizar para abrir la consola\",\"Escanea el código QR al final de Acerca de / Actualizar para abrir la consola\":\"Escanea el código QR al final de Acerca de / Actualizar para abrir la consola\",\"Starting…\":\"Iniciando…\",\"正在启动…\":\"Iniciando…\",\"正在啟動…\":\"Iniciando…\",\"Iniciando…\":\"Iniciando…\",\"Error\":\"Error\",\"错误\":\"Error\",\"錯誤\":\"Error\"}"})
	readonly property var scDict: JSON.parse(scDicts[scLang] || scDicts.en)
	function scT(s) { return scDict[s] || s }
	// Translated literals reach this through Math.scI18n: ids here are not visible from every file.
	QtObject {
		id: scI18n
		function t(s) { return root.scT(s) }
	}
	// Evaluated while this file's bindings are enabled, before any Loader below creates its content.
	readonly property bool scI18nShared: { Math.scI18n = scI18n; return true }
	function scIcon(id) {
		if (id === "tidal") return "qrc:/Skins/UIKit/Icons/SourceTIDALColored.png"
		if (id === "soundcloud") return "qrc:/Skins/UIKit/Icons/SourceSoundCloudColored.png"
		if (id === "beatport") return "qrc:/Skins/UIKit/Icons/SourceBeatport%20LINKColored.png"
		if (id === "rekordbox") return "qrc:/Skins/UIKit/Icons/SourceEngineRemoteLibrary.png"
		return "file:///data/enginex/ui/icons/" + id + ".png"
	}
	// The gateway appends " [128 BPM 8A]" to a row's label; see labelWithBPM.
	// Catalog previews fill empty columns; rekordbox metadata enters the native Track.
	function scPreview(label) {
		return /\s\[(\d+(?:\.\d+)?) BPM(?: ([0-9]{1,2}[AB]))?\]$/.exec(label || "") || ["", "", ""]
	}

	// Deck art for a streamed track: Engine hands the 7" deck / MicroDeck "" or image://streaming/, so ask the gateway by title+artist.
	// Native song-name bindings invalidate on track changes; retry only while metadata is missing.
	function scDeckArtUrl(deck, path, tick, metadata) {
		const p = String(path || "")
		if (p !== "" && p !== "image://streaming/") return p
		const t = k => (root.scTr("/Engine/Deck" + deck + "/Track/" + k) || {})
		if (!t("SongLoaded").state) return p
		const title = scPlainTitle(t("SongName").string || "")
		if (title === "") return p
		return "http://127.0.0.1:8080/v1/enginex/art?song=" + encodeURIComponent(title) + "&artist=" + encodeURIComponent(t("ArtistName").string || "")
	}
	function scDeckArtPending(deck, path, url) {
		if (path !== "" && path !== "image://streaming/") return false
		const loaded = root.scTr("/Engine/Deck" + deck + "/Track/SongLoaded")
		return !!loaded && loaded.state && String(url).indexOf("http://127.0.0.1:8080/v1/enginex/art?") !== 0
	}
	property int scMidiTargetDeck: 3
	property int scMidiLastAckSeq: 0
	property real scMidiLastApplyMs: 0
	property real scMidiSendAt: 0
	property bool scMidiActive: false
	property int scMidiFailCount: 0
	property var scMidiXhr: null
	function scMidiInitBridge() {
		if (!Math.scMidiBridge || !Math.scMidiBridge.installed) {
			Math.scMidiBridge = {
				installed: true,
				enabled: false,
				connected: false,
				helperOnline: false,
				lastError: "",
				wake: function() {
					root.scMidiFailCount = 0
					Math.scMidiBridge.enabled = true
					scMidiPollTimer.interval = 16
					scMidiPollTimer.restart()
				},
				stop: function() {
					root.scMidiActive = false
					Math.scMidiBridge.enabled = false
					scMidiPollTimer.stop()
				}
			}
		}
		const probe = new XMLHttpRequest()
		probe.onreadystatechange = function() {
			if (probe.readyState !== 4) return
			if (probe.status === 200) {
				try {
					const st = JSON.parse(probe.responseText)
					Math.scMidiBridge.helperOnline = true
					Math.scMidiBridge.connected = !!st.connected
					Math.scMidiBridge.enabled = !!st.enabled
					Math.scMidiBridge.lastError = st.error ? String(st.error) : ""
					if (st.targetDeck) root.scMidiTargetDeck = st.targetDeck
					if (st.enabled) Math.scMidiBridge.wake()
					return
				} catch (e) {}
			}
			Math.scMidiBridge.helperOnline = false
		}
		probe.open("GET", "http://127.0.0.1:17838/status")
		probe.send("")
	}
	function scMidiReadDeck(d) {
		const b = "/Engine/Deck" + d + "/"
		const tLoaded = root.scTr(b + "Track/SongLoaded"), tPlay = root.scTr(b + "PlayState")
		const tPos = root.scTr(b + "Track/TrackPosition"), tLen = root.scTr(b + "Track/TrackLength"), tSr = root.scTr(b + "Track/SampleRate")
		const tSpd = root.scTr(b + "Speed"), tRng = root.scTr(b + "SpeedRange"), tKey = root.scTr(b + "Track/KeyLock")
		const tSync = root.scTr(b + "Sync"), tLoop = root.scTr(b + "Track/LoopEnableState"), tBrw = root.scTr("/GUI/ShowBrowseView")
		const lenS = tLen ? (tLen.unnormalized || 0) : 0, posS = tPos ? (tPos.unnormalized || 0) : 0, sr = (tSr && tSr.value > 0) ? tSr.value : 44100
		return {
			songLoaded: !!(tLoaded && tLoaded.state), playing: !!(tPlay && tPlay.state),
			posNorm: lenS > 0 ? (posS / lenS) : 0.0, durationSec: lenS > 0 ? (lenS / sr) : 0.0,
			speed: tSpd ? tSpd.value : 0.5, speedRangeIndex: tRng ? tRng.index : 0,
			speedRangeCount: (tRng && tRng.entries) ? tRng.entries.length : 4,
			keylock: !!(tKey && tKey.state), sync: !!(tSync && tSync.state),
			loopEnabled: !!(tLoop && tLoop.state), browseOpen: !!(tBrw && tBrw.state)
		}
	}
	function scMidiApplyOps(r) {
		if (!r || !r.seq) return
		const d = r.targetDeck || 3, b = "/Engine/Deck" + d + "/", v = r.values || ({})
		if (v.vinylMode !== undefined) { const t = root.scTr(b + "ExternalScratchWheelScratchEnable"); if (t) t.state = !!v.vinylMode }
		if (v.jogTouch !== undefined) { const t = root.scTr(b + "ExternalScratchWheelTouch"); if (t) t.value = v.jogTouch ? 1.0 : 0.0 }
		if (v.jogMoveTicks !== undefined && v.jogMoveTicks !== 0) {
			const t = root.scTr(b + "ExternalScratchWheelMove")
			if (t) {
				if (v.jogMoveTicks > 0) t.incValue(v.jogMoveTicks, 0.0, 0.0, false, true, 0.0)
				else t.decValue(-v.jogMoveTicks, 0.0, 0.0, false, true, 0.0)
			} else if (v.setPosNorm !== undefined) { const tp = root.scTr(b + "Track/SetSongPosition"); if (tp) tp.value = v.setPosNorm }
		} else if (v.setPosNorm !== undefined) { const t = root.scTr(b + "Track/SetSongPosition"); if (t) t.value = v.setPosNorm }
		if (v.nudgeFwd !== undefined) { const t = root.scTr(b + "Track/NudgeForward"); if (t) t.value = v.nudgeFwd }
		if (v.nudgeBwd !== undefined) { const t = root.scTr(b + "Track/NudgeBackward"); if (t) t.value = v.nudgeBwd }
		if (v.speed !== undefined) { const t = root.scTr(b + "Speed"); if (t) t.setValue(v.speed, 1, 0) }
		if (v.speedOffsetUp !== undefined) { const t = root.scTr(b + "SpeedOffsetUp"); if (t) t.state = !!v.speedOffsetUp }
		if (v.speedOffsetDown !== undefined) { const t = root.scTr(b + "SpeedOffsetDown"); if (t) t.state = !!v.speedOffsetDown }
		if (v.speedNeutral !== undefined) { const t = root.scTr(b + "SpeedNeutral"); if (t) t.state = !!v.speedNeutral }
		if (v.play !== undefined) { const t = root.scTr(b + "Play"); if (t) t.state = !!v.play }
		if (v.cueHold !== undefined) { const t = root.scTr(b + "Track/CueAction"); if (t) t.value = v.cueHold ? 1.0 : 0.0 }
		const acts = r.actions || []
		for (let i = 0; i < acts.length; i++) {
			const a = acts[i].action
			if (a === "toggle_play") { const tp = root.scTr(b + "Play"), tps = root.scTr(b + "PlayState"); if (tp) tp.state = !(tps ? tps.state : tp.state) }
			else if (a === "track_next") { const t = root.scTr(b + "Track/NextTrack"); if (t) t.state = true }
			else if (a === "track_prev") { const t = root.scTr(b + "Track/PreviousTrack"); if (t) t.state = true }
			else if (a === "seek_forward") { const t = root.scTr(b + "Track/SeekForward"); if (t) t.state = true }
			else if (a === "seek_backward") { const t = root.scTr(b + "Track/SeekBackward"); if (t) t.state = true }
			else if (a === "loop_in") { const t = root.scTr(b + "Track/LoopIn"); if (t) t.state = true }
			else if (a === "loop_out") { const t = root.scTr(b + "Track/LoopOut"); if (t) t.state = true }
			else if (a === "reloop_exit") { const t = root.scTr(b + "Track/Reloop"); if (t) t.state = true }
			else if (a === "loop_halve") { const t = root.scTr(b + "Track/LoopHalveDouble"); if (t) t.decValue(0.1, 0.0, 1.0, false, false) }
			else if (a === "loop_double") { const t = root.scTr(b + "Track/LoopHalveDouble"); if (t) t.incValue(0.1, 0.0, 1.0, false, false) }
			else if (a === "cycle_tempo_range") { const t = root.scTr(b + "SpeedRange"); if (t) { const c = t.entries ? t.entries.length : 4; t.index = (t.index + 1) % c } }
			else if (a === "toggle_keylock") { const t = root.scTr(b + "Track/KeyLock"); if (t) t.state = !t.state }
			else if (a === "toggle_sync") { const ts = root.scTr(b + "Sync"), tu = root.scTr(b + "UnSync"); if (ts && !ts.state) ts.state = true; else if (tu) tu.state = true }
			else if (a === "load_selected_track") { const t = root.scTr("/Client/Librarian/LoadToDeck" + d); if (t) t.state = true }
			else if (a === "toggle_browse_view") { const t = root.scTr("/GUI/ShowBrowseView"); if (t) t.state = !t.state }
			else if (a === "browse_scroll") {
				const st = acts[i].steps || 0, t = root.scTr(st > 0 ? "/Qml/ControlFocus/Increment" : "/Qml/ControlFocus/Decrement")
				for (let s = 0; s < Math.min(8, Math.abs(st)); s++) if (t) t.state = true
			}
		}
		scMidiLastAckSeq = r.seq
	}
	Timer {
		id: scMidiPollTimer
		interval: 16; running: false; repeat: true
		onTriggered: {
			if (!root.scUiLoaded) return
			let x = root.scMidiXhr
			if (!x) {
				x = new XMLHttpRequest()
				root.scMidiXhr = x
				x.onreadystatechange = function() {
					if (x.readyState !== 4) return
					if (x.status === 200) {
						try {
							const r = JSON.parse(x.responseText)
							root.scMidiFailCount = 0
							root.scMidiActive = !!r.enabled
							if (Math.scMidiBridge) {
								Math.scMidiBridge.helperOnline = true
								Math.scMidiBridge.enabled = !!r.enabled
							}
							if (r.targetDeck) root.scMidiTargetDeck = r.targetDeck
							if (r.seq) {
								root.scMidiApplyOps(r)
								root.scMidiLastApplyMs = Math.max(0.5, (Date.now() - root.scMidiSendAt) * 0.5)
							}
							if (!r.enabled) {
								scMidiPollTimer.stop()
							} else {
								scMidiPollTimer.interval = 16
							}
							return
						} catch (e) {}
					}
					root.scMidiActive = false
					root.scMidiFailCount = (root.scMidiFailCount || 0) + 1
					if (Math.scMidiBridge) {
						Math.scMidiBridge.helperOnline = false
						Math.scMidiBridge.lastError = "MIDI Mapper helper unreachable"
					}
					if (root.scMidiFailCount >= 3) {
						scMidiPollTimer.stop()
					} else {
						scMidiPollTimer.interval = 2000
					}
				}
			}
			if (x.readyState > 0 && x.readyState < 4) return
			const body = { action: "poll", deckState: root.scMidiReadDeck(root.scMidiTargetDeck || 3) }
			if (root.scMidiLastAckSeq > 0) {
				body.ackSeq = root.scMidiLastAckSeq
				body.ackApplyMs = root.scMidiLastApplyMs
				root.scMidiLastAckSeq = 0
			}
			root.scMidiSendAt = Date.now()
			x.open("POST", "http://127.0.0.1:17838/action")
			x.setRequestHeader("Content-Type", "application/json")
			x.send(JSON.stringify(body))
		}
	}
	function scPlainTitle(song) { return (song || "").replace(/\s\[\d+ BPM(?: [0-9]{1,2}[AB])?\]$/, "") }
	// Engine's messages name its one streaming client; say which service is showing.
	// A deck's track says which service it is from when it has (scOwnService); otherwise the selected service speaks for it.
	function scBrand(s, deck) {
		const id = scOwnService(deck) || scScope
		const service = scServices.find(v => v.id === id)
		return s && service && id !== "tidal" ? String(s).replace(/TIDAL/gi, service.name) : s
	}
	// #305: every service rides Engine's TIDAL slot, so a deck's track reports the source "TIDAL" whoever it comes from, and Engine passes
	// nothing else about a loaded track to QML. scSwapStemmed records a service per deck as the track loads: the slot's own backend (the
	// selected service then; real TIDAL under the tidal scope while a TIDAL account is paired, whatever the gateway would say of a
	// coinciding id), which the gateway's answer to the lookup scSwapStemmed makes then replaces with the track's own (the gateway also
	// plays its known tracks in the tidal scope when no TIDAL account is paired, so there its valid answer counts). The deck header draws that service's mark (the same
	// icons as the Source list and the login dialogs); only a deck with no record (a track already loaded when the UI started) falls back to
	// the selected service.
	property var scDeckService: ({})
	property var scLoadSeq: ({}) // deck -> its load counter: only the answer to the deck's latest load counts
	function scNoteService(deck, id) {
		const all = Object.assign({}, scDeckService)
		all[deck] = id
		scDeckService = all
	}
	// The service the gateway named on an answer (the response header), read from the one header or, failing that, from the whole list;
	// only a whole, known service id counts.
	function scServiceOf(x) {
		const id = String(x.getResponseHeader("X-Enginex-Provider") || (/^x-enginex-provider:([^\r\n]*)/im.exec(x.getAllResponseHeaders() || "") || [])[1] || "").trim()
		return scServices.some(v => v.id === id) ? id : ""
	}
	function scOwnService(deck) {
		const id = deck > 0 ? scDeckService[deck] : ""
		return id && scServices.some(v => v.id === id) ? id : ""
	}
	function scSlotIcon(source, deck) {
		// A shadow deck's copy is a local file (no source): it shows the mark of the service its source deck plays from.
		const shadow = !source && deck > 0 && scShadowHead[deck] ? scShadowHead[deck].service || "" : ""
		if (shadow) return shadow === "tidal" || scServices.some(v => v.id === shadow) ? scIcon(shadow) : ""
		const id = scOwnService(deck) || scScope
		return source === "TIDAL" && id && id !== "tidal" ? scIcon(id) : ""
	}
	// Capture manual and auto-detected IANA time zones via stock Planck.timeDateController
	// signals and persist them through stream-sync (/data/enginex/state/timezone) without
	// interposing setenv/unsetenv in Engine. Treat UTC as an unsolicited fallback only
	// shortly after boot and only while the time-zone picker has not been used; a UTC
	// chosen in the picker (or after the boot window) is saved like any zone.
	property bool scTimeZoneBootWindowOpen: true
	Timer {
		interval: 30000; running: true; repeat: false
		onTriggered: root.scTimeZoneBootWindowOpen = false
	}
	property string scLastGoodTimeZone: ""
	property string scPendingTimeZone: ""
	property bool scRestoringTimeZone: false
	property bool scTimeZonePickerUsed: false
	property bool scTimeZonePickerHooked: false
	function scHookTimeZonePicker() {
		if (scTimeZonePickerHooked || typeof Planck === "undefined" || !Planck) return
		const p = Planck.getProperty("/GUI/ShowTimeZoneView")
		if (!p || !p.translator) return
		scTimeZonePickerHooked = true
		if (p.translator.state) scTimeZonePickerUsed = true
		if (p.translator.stateChanged) {
			p.translator.stateChanged.connect(function() {
				if (p.translator.state) root.scTimeZonePickerUsed = true
			})
		}
	}
	function scCheckTimeZonePicker() {
		scHookTimeZonePicker()
		if (scTimeZonePickerUsed || typeof Planck === "undefined" || !Planck) return scTimeZonePickerUsed
		const p = Planck.getProperty("/GUI/ShowTimeZoneView")
		if (p && p.translator && p.translator.state) scTimeZonePickerUsed = true
		return scTimeZonePickerUsed
	}
	function scIsBadTimeZone(tz) {
		if (!tz || tz.length < 3 || tz.length > 63) return true
		if (tz === "UTC") return false
		if (tz.indexOf("/") <= 0) return true
		const parts = tz.split("/")
		for (let i = 0; i < parts.length; i++) {
			const s = parts[i]
			if (!s || s === "." || s === ".." || s.length > 32) return true
		}
		return false
	}
	function scNormalizeTimeZone(raw, utc) {
		const s = String(raw || "").trim().replace(/ /g, "_")
		if (utc) return s === "Etc/UTC" ? "Etc/UTC" : "UTC"
		return s
	}
	function scIsFallbackUtc(tz) {
		return tz === "UTC" || tz === "Etc/UTC" || tz === "Universal"
	}
	function scPostTimeZone(tz) {
		if (scIsBadTimeZone(tz)) return
		const x = new XMLHttpRequest()
		x.open("POST", "http://127.0.0.1:8080/v1/enginex/ui?timezone=" + encodeURIComponent(tz))
		x.onreadystatechange = function() {
			if (x.readyState !== 4) return
			if (x.status === 200 && root.scPendingTimeZone === tz) root.scPendingTimeZone = ""
		}
		x.send()
	}
	function scOnTimeZoneChanged() {
		if (scRestoringTimeZone || typeof Planck === "undefined" || !Planck || !Planck.timeDateController) return
		scCheckTimeZonePicker()
		const c = Planck.timeDateController
		const utc = !!c.isSystemTimeZoneUTC()
		const tz = scNormalizeTimeZone(c.getSystemTimeZone(), utc)
		if (scIsBadTimeZone(tz)) return
		if (utc && !scTimeZonePickerUsed && scTimeZoneBootWindowOpen) {
			if (!scRestoringTimeZone && scLastGoodTimeZone !== "" && !scIsFallbackUtc(scLastGoodTimeZone)) {
				scRestoringTimeZone = true
				c.setSystemTimeZone(scLastGoodTimeZone)
				scRestoringTimeZone = false
			}
			return
		}
		scLastGoodTimeZone = tz
		scPendingTimeZone = tz
		scPostTimeZone(tz)
	}
	Connections {
		target: typeof Planck !== "undefined" && Planck ? Planck.timeDateController : null
		ignoreUnknownSignals: true
		function onTimeZoneSelect() { root.scTimeZonePickerUsed = true }
		function onSystemTimeZoneSetSucceeded() { root.scOnTimeZoneChanged() }
	}
	// 5.3.0.5 Bluetooth speaker output: which output pair a connected speaker gets (GET/POST /v1/enginex/bluetooth, loopback).
	// The names are the API's; the panel shows them as the deck names its outputs.
	property var scBtLayers: []
	property string scBtLayer: ""
	function scBtLabel(name) { return name === "Master" ? "Main" : name }
	function scBtLabels(names) { return names.map(scBtLabel) }
	function scBtReply(x) {
		if (x.readyState !== 4 || x.status !== 200) return
		const r = JSON.parse(x.responseText)
		scBtLayers = r.layers || []
		scBtLayer = r.assignLayer || ""
	}
	function scBtLoad() {
		const x = new XMLHttpRequest()
		x.open("GET", "http://127.0.0.1:8080/v1/enginex/bluetooth")
		x.onreadystatechange = function() { scBtReply(x) }
		x.send()
	}
	function scBtSet(name) {
		const x = new XMLHttpRequest()
		x.open("POST", "http://127.0.0.1:8080/v1/enginex/bluetooth?assignLayer=" + encodeURIComponent(name))
		x.onreadystatechange = function() {
			if (x.readyState !== 4) return
			if (x.status === 200) scBtReply(x)
			else scBtLoad()
		}
		x.send()
	}
	function scCall(query, done) {
		if (!query && !done) {
			if (!scUiPoll) {
				scUiPoll = new XMLHttpRequest()
				scUiPoll.onreadystatechange = scUiPollReply
			}
			if (scUiPoll.readyState !== 0 && scUiPoll.readyState !== 4) {
				if (Date.now() - scUiPollAt < 10000) return
				scUiPoll.abort()
			}
			scUiPollAt = Date.now()
			scUiPollScope = scScopePending ? "" : scScope
			scUiPoll.open("GET", "http://127.0.0.1:8080/v1/enginex/ui")
			scUiPoll.send()
			return
		}
		// An old source reply must not reopen real TIDAL and log out its carrier.
		const scope = scScopePending ? "" : scScope
		const scopeChange = query && query.indexOf("scope=") === 0
		if (scopeChange) scScopePending++
		const x = new XMLHttpRequest()
		x.open(query ? "POST" : "GET", "http://127.0.0.1:8080/v1/enginex/ui" + (query ? "?" + query : ""))
		x.onreadystatechange = function() {
			if (x.readyState !== 4) return
			if (scopeChange) scScopePending--
			if (x.status !== 200) {
				if (scopeChange) {
					if (scope !== scScope) scOpen(scScope)
					else { scUiDigest = ""; scCall("", function() {}) }
				}
				return
			}
			const reply = JSON.parse(x.responseText)
			if (scope !== scScope || scScopePending) delete reply.scope
			if (!reply.fxSelectorReady) scApply(reply)
			if (done) done(reply)
		}
		x.send()
	}
	property bool scUsbPreparing: false
	property string scUsbPrepareKind: "usb"
	property string scUsbPrepareState: ""
	property int scUsbPrepareDone: 0
	property int scUsbPrepareTotal: 0
	property string scUsbPrepareError: ""
	readonly property var scBrowseProp: Planck.getProperty("/GUI/ShowBrowseView")
	function scBrowserVisible() {
		return !!(root.scBrowseProp && root.scBrowseProp.translator && root.scBrowseProp.translator.state) ||
			!!(typeof PlanckGUI !== "undefined" && PlanckGUI.views && PlanckGUI.views.sourceScreenView && PlanckGUI.views.sourceScreenView.visible)
	}
	function scFormatCount(n) {
		const v = n > 0 ? (n - (n % 1)) : 0
		const s = "" + v
		return s.replace(/\B(?=(\d{3})+(?!\d))/g, ",")
	}
	function scUsbLoadingText() {
		if (root.scUsbPrepareError) return root.scT(root.scUsbPrepareError)
		// A first import too large for the mount goes on after it, and a remount opens it (#301);
		// Waiting keeps the existing banner visible until publication is safe.
		if (root.scUsbPrepareState === "publishing") return root.scT("Opening rekordbox library…")
		if (root.scUsbPrepareState === "waiting") return root.scT("Waiting for other decks to finish…")
		const base = root.scUsbPrepareState === "importing" ? root.scT("Importing rekordbox library…") :
			root.scUsbPrepareKind === "sd" ? root.scT("Loading SD card…") : root.scT("Loading USB…")
		if (root.scUsbPrepareTotal > 0) return base + " (" + root.scFormatCount(root.scUsbPrepareDone) + " / " + root.scFormatCount(root.scUsbPrepareTotal) + ")"
		return base
	}
	Timer { interval: 2000; repeat: true; running: root.scUsbPreparing && root.scBrowserVisible(); onTriggered: root.scCall() }
	property var scUiPoll: null
	property int scScopePending: 0
	property bool scTidalLogoutPending: false
	property string scUiPollScope: ""
	property real scUiPollAt: 0
	property string scUiDigest: ""
	property real scUiAppliedAt: 0
	function scUiPollReply() {
		if (scUiPoll.readyState !== 4 || scUiPoll.status !== 200 || scScopePending || scUiPollScope !== scScope) return
		// Unchanged settings (stream-sync's digest): skip the parse and the writes,
		// but re-apply every 30 s in case a local change raced a reply.
		const digest = scUiPoll.getResponseHeader("X-UI-Digest") || "", now = Date.now()
		if (digest && digest === scUiDigest && now - scUiAppliedAt < 30000) { scEnsureTidal(); return }
		const prevScope = scScope
		const wasLoaded = typeof scUiLoaded !== "undefined" && scUiLoaded
		const wasIn = wasLoaded && prevScope && prevScope !== "tidal" && Array.isArray(scLoggedIn) ? scLoggedIn.indexOf(prevScope) >= 0 : null
		scApply(JSON.parse(scUiPoll.responseText))
		scUiDigest = digest; scUiAppliedAt = now
		if (typeof scLoginOpen !== "undefined" && scLoginOpen && Array.isArray(scLoggedIn) && scLoggedIn.indexOf(scLoginOpen) >= 0 && typeof scSources !== "undefined" && Array.isArray(scSources) && scSources.indexOf(scLoginOpen) >= 0) {
			const target = scLoginOpen
			scLogin = ""
			scLoginOpen = ""
			scOpen(target)
			return
		}
		if (wasIn !== null && scScope === prevScope && Array.isArray(scLoggedIn) && (scLoggedIn.indexOf(prevScope) >= 0) !== wasIn) {
			const nowIn = !wasIn
			if (nowIn && typeof scLogin !== "undefined" && scLogin === prevScope) scLogin = ""
			if (typeof Planck !== "undefined" && Planck && Planck.librarianController && Planck.librarianController.streamingPlaylistsController)
				Planck.librarianController.streamingPlaylistsController.invalidateUI()
			if (nowIn && typeof scEnterTimer !== "undefined" && scEnterTimer) {
				scEnterTries = 8
				scEnterTimer.start()
			}
		}
	}
	function scApply(v) {
		scUsbPreparing = !!v.usbPreparing
		const up = v.usbPrepare || null
		scUsbPrepareKind = (up && up.kind) ? String(up.kind) : "usb"
		scUsbPrepareState = (up && up.state) ? String(up.state) : ""
		scUsbPrepareDone = (up && up.done) ? Number(up.done) : 0
		scUsbPrepareTotal = (up && up.total) ? Number(up.total) : 0
		scUsbPrepareError = (up && up.state === "error" && up.error) ? String(up.error) : ""
		if (v.fxSelectorAvailable !== undefined) {
			scFxMasterBypassed = !!v.fxSelectorAvailable
			scFxSelectorAvailable = scFxMasterBypassed && (Config.audio.fx.hasDJFx || Config.audio.fx.hasNHFx)
		}
		if (v.colorFxAvailable !== undefined) scColorFxAvailable = !!v.colorFxAvailable
		scEnsureTidal()
		if (v.version) scVersion = v.version
		if (v.buildTag !== undefined) scBuildTag = String(v.buildTag || "")
		if (v.language) scLang = v.language
		if (v.waveform) scWave = v.waveform
		scQuality = v.quality || "flac"
		scNeteaseMode = v.neteaseMode || "official"
		scUpdateRepo = v.githubRepo || scUpdateRepo
		if (v.accessCode) scAccessCode = v.accessCode
		if (v.consoleUrl !== undefined) scConsoleUrl = v.consoleUrl || ""
		if (v.tunnel) scTunnelApply(v.tunnel)
		if (v.accessCode || v.lanStems !== undefined) root.scLanStemsInfo = v.lanStems || null
		scLanStems = root.scLanStemsLine ? root.scLanStemsLine(root.scLanStemsInfo, scLang) : ""
		scMasterLimiter = !!v.masterLimiter
		scAutoGain = !!v.autoGain
		scHifiOutput = !!v.hifiOutput
		if (Array.isArray(v.featuresOff)) scFeaturesOff = v.featuresOff
		if (v.shadowPausedFollow !== undefined) scHookFollows = v.shadowPausedFollow === true
		scAutoAnalyze = !!v.autoAnalyze
		scOmniSource = !!v.omniSource
		scRemoteLoad = !!v.remoteLoad
		scProlinkShare = !!v.prolinkShare
		scPlayer = !!v.player
		scDeckClock = !!v.deckClock
		scFourDeckRole = scIsPlayerBoard && v.fourDeckWaveform ? (v.fourDeckRoleActive || "") : ""
		scFourDeckOn = scIsPlayerBoard && !!v.fourDeckWaveform
		scPairedSetting = scIsPlayerBoard && !!v.fourDeckWaveform && !!v.pairedView
		scFourDeckRoleSetting = v.fourDeckRole || "auto"
		scShadowMode = v.shadowMode || "auto"
		scKeepPlayhead(v.playhead || 0)
		if (v.sources && !scSameItems(scSources, v.sources)) scSources = v.sources
		if (v.loggedIn && !scSameItems(scLoggedIn, v.loggedIn)) scLoggedIn = v.loggedIn
		scTidalLoggedIn = !!v.tidalLoggedIn
		scTidalSynthetic = !!v.tidalSynthetic
		if (v.scope !== undefined) scScope = v.scope
		scRekordboxName = v.rekordboxName || ""
		scBroadcastOn = !!v.broadcastEnabled
		const prevUpfaderEcho = scUpfaderEcho
		scUpfaderEcho = !!v.upfaderEcho
		if (scHasMixer && scTransitionFxView && (!scUiLoaded || scUpfaderEcho !== prevUpfaderEcho)) {
			if (!!scTransitionFxView.enabled !== scUpfaderEcho)
				scTransitionFxView.enabled = scUpfaderEcho
		}
		if (typeof v === "string") scParseSettingsConf(v)
		else if (v) {
			if (v.cueCountdown !== undefined) scCueCountdown = !!v.cueCountdown
			else if (v.cue_countdown !== undefined) scCueCountdown = v.cue_countdown !== "0" && v.cue_countdown !== 0 && v.cue_countdown !== false
			if (v.bpmDecimals !== undefined) scBpmDecimals = parseInt(v.bpmDecimals) === 1 ? 1 : 2
			else if (v.bpm_decimals !== undefined) scBpmDecimals = parseInt(v.bpm_decimals) === 1 ? 1 : 2
			if (v.browserDualColumn !== undefined) scDualColumn = !!v.browserDualColumn
			else if (v.browser_dual_column !== undefined) scDualColumn = v.browser_dual_column === "1" || v.browser_dual_column === 1 || v.browser_dual_column === true
			if (v.tracklistWaveform !== undefined) scTracklistWaveform = !!v.tracklistWaveform
			else if (v.tracklist_waveform !== undefined) scTracklistWaveform = v.tracklist_waveform === "1" || v.tracklist_waveform === 1 || v.tracklist_waveform === true
			if (v.syncGuardPct !== undefined) scSyncGuardPct = parseInt(v.syncGuardPct) || 0
			else if (v.sync_guard_pct !== undefined) scSyncGuardPct = parseInt(v.sync_guard_pct) || 0
			if (v.swapLoopOrder !== undefined) scSwapLoopOrder = !!v.swapLoopOrder
			else if (v.swap_loop_order !== undefined) scSwapLoopOrder = v.swap_loop_order === "1" || v.swap_loop_order === 1 || v.swap_loop_order === true
			if (v.jogInvertLeft !== undefined) scReverseJogLeft = !!v.jogInvertLeft
			else if (v.jog_invert_left !== undefined) scReverseJogLeft = v.jog_invert_left === "1" || v.jog_invert_left === 1 || v.jog_invert_left === true
			if (v.jogInvertRight !== undefined) scReverseJogRight = !!v.jogInvertRight
			else if (v.jog_invert_right !== undefined) scReverseJogRight = v.jog_invert_right === "1" || v.jog_invert_right === 1 || v.jog_invert_right === true
			if (v.sdHighSpeed !== undefined) scSdHighSpeed = !!v.sdHighSpeed
			else if (v.sd_high_speed !== undefined) scSdHighSpeed = v.sd_high_speed === "1" || v.sd_high_speed === 1 || v.sd_high_speed === true
			scSdHighSpeedPending = !!v.sdHighSpeedPending
			if (typeof scSyncReverseJog === "function") scSyncReverseJog(true)
			if (v.ledBrightness !== undefined) scLedBrightness = parseInt(v.ledBrightness) || 100
			else if (v.led_brightness !== undefined) scLedBrightness = parseInt(v.led_brightness) || 100
			if (v.uiScale !== undefined) scUIScale = parseInt(v.uiScale) || 100
			else if (v.ui_scale !== undefined) scUIScale = parseInt(v.ui_scale) || 100
			if (v.stemsEqMode !== undefined) scStemsEqMode = !!v.stemsEqMode
			else if (v.stems_eq_mode !== undefined) scStemsEqMode = v.stems_eq_mode === "1" || v.stems_eq_mode === 1 || v.stems_eq_mode === true
			if (v.beatJumpPads !== undefined) scBeatJumpPads = !!v.beatJumpPads
			else if (v.beat_jump_pads !== undefined) scBeatJumpPads = v.beat_jump_pads === "1" || v.beat_jump_pads === 1 || v.beat_jump_pads === true
			if (v.pitchBendBeatJump !== undefined) scPitchBendBeatJump = !!v.pitchBendBeatJump
			else if (v.pitch_bend_beat_jump !== undefined) scPitchBendBeatJump = v.pitch_bend_beat_jump === "1" || v.pitch_bend_beat_jump === 1 || v.pitch_bend_beat_jump === true
			if (v.restoreBpmOnUnsync !== undefined) scRestoreBpmOnUnsync = !!v.restoreBpmOnUnsync
			else if (v.restore_bpm_on_unsync !== undefined) scRestoreBpmOnUnsync = v.restore_bpm_on_unsync === "1" || v.restore_bpm_on_unsync === 1 || v.restore_bpm_on_unsync === true
			if (v.mixstreamFx && typeof v.mixstreamFx !== "string" && v.mixstreamFx.length === 4) scMixstreamFx = v.mixstreamFx
			else if (typeof v.mixstream_fx === "string") {
				const fx = v.mixstream_fx.split(",").map(s => s.trim()).filter(Boolean)
				if (fx.length === 4) scMixstreamFx = fx
			}
			scFxMsApply(v.fxTimeMode !== undefined ? v.fxTimeMode : v.fx_time_mode,
			            v.fxTimeMs !== undefined ? v.fxTimeMs : v.fx_time_ms)
			if (v.pioneerFx !== undefined) scPioneerFx = v.pioneerFx || "off"
			else if (v.pioneer_fx !== undefined) scPioneerFx = v.pioneer_fx || "off"
		}
		if (scHasStemsEq && scStemsEqMode && !scStemsEqApplied) {
			scStemsEqApplied = true
			for (let ch = 1; ch <= 4; ch++) {
				const m = root.scTr("/Engine/Mixer/Channel" + ch + "/ChannelStrip/Mode")
				if (m) m.index = 1
			}
		}
		const p = Planck.getProperty("/Client/Preferences/Profile/Application/WaveformStyle")
		if (p.translator && (p.translator.index == 1) !== (v.waveform === "rgb"))
			p.translator.index = v.waveform === "rgb" ? 1 : 0
		if (v && v.timezone && !scIsBadTimeZone(String(v.timezone))) {
			if (scLastGoodTimeZone === "") scLastGoodTimeZone = String(v.timezone)
		}
		const wasUiLoaded = scUiLoaded
		scUiLoaded = true
		if (typeof scSyncBpmDecimals === "function") scSyncBpmDecimals()
		if (!wasUiLoaded) {
		if (v.crossfaderReverse === true) scSetCrossfaderReverse(true)
			scWatchStemsEq()
			scMidiInitBridge()
			scHookTimeZonePicker()
			if (typeof Planck !== "undefined" && Planck && Planck.timeDateController) {
				const c = Planck.timeDateController
				const curUtc = !!c.isSystemTimeZoneUTC()
				const curTz = scNormalizeTimeZone(c.getSystemTimeZone(), curUtc)
				if (!curUtc && !scIsBadTimeZone(curTz)) {
					scLastGoodTimeZone = curTz
					if (!v || v.timezone !== curTz) {
						scPendingTimeZone = curTz
						scPostTimeZone(curTz)
					}
				} else if (curUtc && !scTimeZonePickerUsed && scLastGoodTimeZone !== "" && !scIsFallbackUtc(scLastGoodTimeZone)) {
					scRestoringTimeZone = true
					c.setSystemTimeZone(scLastGoodTimeZone)
					scRestoringTimeZone = false
				}
			}
		} else if (scPendingTimeZone !== "") {
			scPostTimeZone(scPendingTimeZone)
		}
		scProbeCueClocks()
	}
	function scSameItems(a, b) {
		if (a === b) return true
		if (!a || !b || a.length !== b.length) return false
		for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false
		return true
	}
	function scFxMsApply(mode, value) {
		scFxTimeMode = mode === "ms" ? "ms" : "beats"
		scFxTimeMs = scFxMsInteger(value)
		if (scFxTimeMode !== "ms") scFxMsWanted = -1
	}
	function scFxMsInteger(value) {
		const text = String(value)
		if (!/^[0-9]+$/.test(text) || text.length > 10) return 500
		const n = Number(text)
		return n <= 4294967295 ? Math.max(10, Math.min(4000, n)) : 500
	}
	function scParseSettingsConf(text) {
		let fxMode = "beats", fxMs = 500
		scCueCountdown = true // default on: only an explicit cue_countdown=0 turns it off
		scBpmDecimals = 2
		scTracklistWaveform = true
		root.scReverseJogLeft = false
		root.scReverseJogRight = false
		root.scSdHighSpeed = false
		root.scHifiOutput = false
		let restoreBpm = false // assigned once below: no Off/On blink on the controller's centre LED
		for (const line of (text || "").split("\n")) {
			const eq = line.indexOf("=")
			if (eq < 0) continue
			const key = line.slice(0, eq).trim()
			const val = line.slice(eq + 1).trim()
			if (key === "browser_dual_column") root.scDualColumn = val === "1"
			else if (key === "tracklist_waveform") root.scTracklistWaveform = val !== "0" && val !== "false"
			else if (key === "cue_countdown") root.scCueCountdown = val !== "0"
			else if (key === "bpm_decimals") root.scBpmDecimals = val === "1" ? 1 : 2
			else if (key === "sync_guard_pct") root.scSyncGuardPct = parseInt(val) || 0
			else if (key === "swap_loop_order") root.scSwapLoopOrder = val === "1"
			else if (key === "jog_invert_left") root.scReverseJogLeft = val === "1" || val === "true"
			else if (key === "jog_invert_right") root.scReverseJogRight = val === "1" || val === "true"
			else if (key === "sd_high_speed") root.scSdHighSpeed = val === "1" || val === "true"
			else if (key === "hifi_output") root.scHifiOutput = root.scIsPlayerBoard && (val === "1" || val === "true")
			else if (key === "led_brightness") root.scLedBrightness = parseInt(val) || 100
			else if (key === "ui_scale") root.scUIScale = parseInt(val) || 100
			else if (key === "stems_eq_mode") root.scStemsEqMode = val === "1"
			else if (key === "beat_jump_pads") root.scBeatJumpPads = val === "1"
			else if (key === "pitch_bend_beat_jump") root.scPitchBendBeatJump = val === "1" || val === "true"
			else if (key === "restore_bpm_on_unsync") restoreBpm = val === "1" || val === "true"
			else if (key === "mixstream_fx") {
				const fx = val.split(",").map(s => s.trim()).filter(Boolean)
				if (fx.length === 4) root.scMixstreamFx = fx
			}
			else if (key === "fx_time_mode" && line.trim().indexOf("fx_time_mode=") === 0) fxMode = line.trim().slice(13) === "ms" ? "ms" : "beats"
			else if (key === "fx_time_ms" && line.trim().indexOf("fx_time_ms=") === 0) fxMs = scFxMsInteger(line.trim().slice(11))
			else if (key === "pioneer_fx") root.scPioneerFx = val || "off"
		}
		root.scRestoreBpmOnUnsync = restoreBpm
		if (typeof scSyncReverseJog === "function") scSyncReverseJog(true)
		if (typeof scSyncBpmDecimals === "function") scSyncBpmDecimals()
		scFxMsApply(fxMode, fxMs)
	}
	function scSyncBroadcastMeta() {
		if (!scBroadcastOn) return
		const decks = (root.activeDecks || []).map(d => parseInt(d)).concat(root.scDeckList())
		for (const d of decks) {
			const play = Planck.getProperty("/Engine/Deck" + d + "/PlayState")
			if (!(play && play.translator && play.translator.state)) continue
			const pTitle = Planck.getProperty("/Engine/Deck" + d + "/Track/SongName")
			const pArtist = Planck.getProperty("/Engine/Deck" + d + "/Track/ArtistName")
			const title = scPlainTitle(pTitle && pTitle.translator ? pTitle.translator.string : "")
			const artist = pArtist && pArtist.translator ? pArtist.translator.string : ""
			if (!title && !artist) continue
			const key = artist + " - " + title
			if (key === scLastBroadcastTrack) return
			scLastBroadcastTrack = key
			const x = new XMLHttpRequest()
			x.open("POST", "http://127.0.0.1:8080/v1/enginex/broadcast/metadata?artist=" + encodeURIComponent(artist) + "&title=" + encodeURIComponent(title))
			x.send()
			return
		}
	}
	Timer {
		interval: 2000; repeat: true
		running: root.scBroadcastOn
		onTriggered: root.scSyncBroadcastMeta()
	}
	// Settings and the Control Center selector both switch the palette here.
	function scSetWave(id) {
		if (id === "rgb" && scWave !== "rgb") {
			PlanckGUI.views.prompts.post({
				type: Prompt.Default,
				title: (Math.scI18n ? Math.scI18n.t("Создание RGB-волновой формы") : "Создание RGB-волновой формы"),
				message: (Math.scI18n ? Math.scI18n.t("RGB-волновая форма и обзор трека будут созданы при загрузке на деку.") : "RGB-волновая форма и обзор трека будут созданы при загрузке на деку."),
				options: Prompt.Ok
			})
		}
		scWave = id
		scCall("waveform=" + id)
	}
	function scSetSource(id, on) {
		if (!scUiLoaded) return
		const list = scSources.filter(s => s !== id)
		if (on) list.push(id)
		scCall("sources=" + list.join(","))
	}
	// Every service is backed by Engine's TIDAL provider; the gateway follows the scope.
	function scTidalProvider() {
		for (let i = 0; i < scProviders.count; i++) {
			const watcher = scProviders.objectAt(i)
			if (watcher && watcher.tidalProvider) return watcher.tidalProvider
		}
		return null
	}
	function scGatewayLogin(tp) {
		if (tp && !tp.loggedIn) {
			scTidalLogoutPending = false
			tp.loginToService(
				JSON.stringify({provider: tp.name, accessToken: "enginex", refreshToken: "enginex"}),
				1, "userInterfaceLogin")
		}
	}
	function scOpen(id) {
		if (!id || !scUiLoaded || scSources.indexOf(id) < 0) return
		if (id !== "tidal" && scLoggedIn.indexOf(id) < 0) {
			if (id !== "rekordbox") {
				root.scLoginOpen = id
				scLoginBegin(id)
			}
			return
		}
		root.scLoginOpen = ""
		scAskedAt = Date.now()
		scScope = id // before Engine's TIDAL client can raise a prompt; scApply confirms it
		if (id !== "tidal") scTidalLoginPending = false
		if (scScopePending) return // Send source changes in order; keep the latest intent.
		scEnsureTidal()
		scCall("scope=" + id, function() {
			if (scScope !== id) { scOpen(scScope); return }
			const tp = scTidalProvider()
			console.warn("EngineX load step=carrier action=open scope=" + id + " loggedIn=" + !!(tp && tp.loggedIn))
			scTidalLoginPending = !!(id === "tidal" && scUiLoaded && !root.scTidalLoggedIn && (root.scTidalSynthetic || (tp && !tp.loggedIn)))
			if (id !== "tidal" || root.scTidalLoggedIn) scGatewayLogin(tp)
			else if (scUiLoaded && root.scTidalSynthetic && tp && tp.loggedIn) {
				scTidalLogoutPending = true
				Planck.librarianController.streamingInterfaceController.logoutOfProvider(tp)
			}
			Planck.librarianController.streamingPlaylistsController.invalidateUI()
			scSelectPending = !scTidalLoginPending && !scSelectTidal()
			scEnterTries = 8
			scEnterTimer.start()
		})
	}

	// Engine's own login and pairing prompts for that provider belong to a tap on a
	// service in the source list. Engine also raises them by itself, for instance
	// after a restart with TIDAL last shown or for a track from an old TIDAL login,
	// and then asked to log in to TIDAL again and again (#48). Close those as the
	// cross would.
	property double scAskedAt: 0
	// The local gateway logs Engine's TIDAL client in at once for every other service,
	// so its login, pairing and "Connecting to" boxes would only flash up with the
	// TIDAL name. They stay closed unless TIDAL itself is open.
	function scQuiet() { return scSources.indexOf("tidal") < 0 || (scScope !== "" && scScope !== "tidal") }
	function scUnasked(provider) {
		if (Date.now() - scAskedAt < 120000) return false
		const c = Planck.librarianController.streamingInterfaceController
		if (provider && !provider.loggedIn && c.selectedProvider === provider) c.cancelPairing()
		c.restorePreviouslySelectedSource()
		return true
	}
	property string scLogin: ""
	property string scLoginOpen: ""
	property string scLoginStatus: ""
	property bool scLoginLocal: false
	property int scLoginSerial: 0
	function scLoginRequest(method, id, done) {
		const x = new XMLHttpRequest()
		x.open(method, "http://127.0.0.1:8080/v1/enginex/login?provider=" + id)
		x.onreadystatechange = function() {
			if (x.readyState !== 4 || scLogin !== id) return
			if (x.status === 200) done(JSON.parse(x.responseText))
			else scLoginStatus = "error"
		}
		x.send()
	}
	function scLoginBegin(id) {
		scLogin = id
		scLoginStatus = "starting"
		scLoginRequest("POST", id, function(v) {
			scLoginSerial++
			scLoginStatus = v.status
			scLoginLocal = /:8080\/m\//.test(v.target || "")
		})
	}
	function scLoginDone() {
		const target = root.scLoginOpen
		scLogin = ""
		root.scLoginOpen = ""
		scCall("", function() {
			if (target && scSources.indexOf(target) >= 0 && scLoggedIn.indexOf(target) >= 0) {
				scOpen(target)
				return
			}
			Planck.librarianController.streamingPlaylistsController.invalidateUI()
			scEnterTries = 8
			scEnterTimer.start()
		})
	}
	Timer {
		interval: 2000; repeat: true
		// An expired code waits for a tap: renewing it here redrew the code every
		// two seconds whenever NetEase kept calling fresh ones expired.
		running: scLogin !== "" && ["starting", "error", "expired"].indexOf(scLoginStatus) < 0
		onTriggered: {
			const id = scLogin
			scLoginRequest("GET", id, function(v) {
				if (v.status === "done") scLoginDone()
				else scLoginStatus = v.status
			})
		}
	}
	// The playlists are one level down; open them so a source never looks empty.
	property int scEnterTries: 0
	property bool scSelectPending: false
	property bool scTidalLoginPending: false
	// The row may not exist yet right after the provider is re-enabled, and a
	// delegate can be recycled, so find it in the model rather than the view.
	function scSelectTidal() {
		const tp = scTidalProvider()
		if ((scScope !== "tidal" || scTidalLoggedIn) && tp && !tp.loggedIn) return false

		const sources = Planck.librarianController.browserSourceControllerPtr()
		const model = sources.model()
		for (let i = 0; i < model.rowCount(); i++) {
			const index = model.index(i, 0)
			if (["TIDAL", "Tidal"].indexOf(model.data(index, scSourceNameRole)) >= 0) {
				sources.select(index)
				return true
			}
		}
		return false
	}
	readonly property int scSourceNameRole: 257
	function scSourceTypeText(model, row) {
		const roles = model && model.roles ? model.roles() : null
		if (row < 0 || !roles || roles.typeText === undefined) return ""
		return String(model.data(model.index(row, 0), roles.typeText) || "")
	}
	// Every service depends on Engine's TIDAL provider. A saved profile can turn it
	// off, which would leave all four service rows doing nothing.
	function scEnsureTidal() {
		for (let i = 0; i < scProviders.count; i++) {
			const watcher = scProviders.objectAt(i)
			if (watcher) watcher.ensure()
		}
	}
	function scFindMyPlaylists(item) {
		if (item.objectName === "Browser_Collection_StackView_ViewDelegate" && item.visible && item.modelData && item.modelData.display === "My Playlists")
			return item
		for (let i = 0; item.children && i < item.children.length; i++) {
			const found = scFindMyPlaylists(item.children[i])
			if (found) return found
		}
		return null
	}
	Timer {
		id: scEnterTimer
		interval: 300; repeat: true
		onTriggered: {
			// logoutOfProvider finishes asynchronously. Wait before selecting the
			// same carrier again, then request its stock login even if current.
			if (scTidalLoginPending) {
				if (scScope !== "tidal") { scTidalLoginPending = false; return }
				const tp = scTidalProvider()
				if (tp && !tp.loggedIn) {
					scTidalLoginPending = false
					scSelectTidal()
					Planck.librarianController.streamingInterfaceController.showAddAccountDialog(tp)
				}
				return
			}

			if (scSelectPending) scSelectPending = !scSelectTidal()
			const row = scFindMyPlaylists(uiContainer)
			if (row) row.push()
			if (row || --scEnterTries <= 0) stop()
		}
	}
	Timer {
		interval: 3000; running: true; repeat: true; triggeredOnStart: true
		onTriggered: scCall("")
	}
	// Remote Load (LAN API, off by default): while the switch is on, tell webui
	// what this unit's decks hold and load the file a LAN client asked for onto
	// an idle deck this unit owns. Playback is never touched: a playing deck is
	// refused, checked again right before the load. Engine loads asynchronously;
	// play pressed in that window is refused only by Engine's Lock Playing Deck,
	// so a load is refused while that preference reads Off.
	property var scRemoteActive: null // {id, deck, file, path, until, before, fresh}: waiting for Engine to show the track
	property var scRemoteUpdates: [] // request results for the next poll
	property var scRemoteSent: [] // results in the poll in flight, queued again if it fails
	property var scRemoteXhr: null
	property real scRemoteAt: 0
	property var scRemotePositions: ({}) // deck -> position at the last look (scRemoteBusy)
	property var scRemoteMovedAt: ({}) // deck -> when its position last moved
	Timer {
		interval: 500; repeat: true; running: root.scRemoteLoad
		onTriggered: root.scRemotePoll()
		// Only when the switch turns off: no work at all while it stays off.
		onRunningChanged: if (!running) root.scRemoteReset()
	}
	function scRemoteReset() {
		if (scRemoteActive || scRemoteUpdates.length || scRemoteSent.length) { scRemoteActive = null; scRemoteUpdates = []; scRemoteSent = [] }
	}
	// Decks this unit may load: not held by a peer; on a player its own decks, on a
	// 2-deck console decks 1 and 2 only.
	function scRemoteLocal(d) { return !root.scDeckLocked(d) && (root.scIsPlayerBoard ? root.scDeckList().indexOf(d) >= 0 : root.scCanFourDeck || d <= 2) }
	// Busy: Engine plays the deck, or it is audible without PlayState. On a real
	// SC LIVE 4 PlayState stayed false with CUE held (preview), while scratching
	// and while searching, and a load replaced the previewed track. Those move the
	// position, so a position that moved in the last 1.5 s counts, and so does a
	// touched jog wheel or platter, which is about to move it.
	function scRemoteBusy(d) {
		const p = root.scShadowProperties(d)
		const now = Date.now()
		const pos = p.position.value
		// A first position (switch-on, a deck that just loaded) has no history and
		// counts as moved, so a CUE held right after a load is not missed.
		if (pos !== undefined && pos !== scRemotePositions[d]) scRemoteMovedAt[d] = now
		scRemotePositions[d] = pos
		return !!p.play.state || !!p.touch.state || !!p.platterTouch.state || now - (scRemoteMovedAt[d] || 0) < 1500
	}
	function scRemoteDecks() {
		const decks = []
		for (let d = 1; d <= 4; d++) {
			const p = root.scShadowProperties(d)
			decks.push({deck: d, local: root.scRemoteLocal(d), loaded: !!p.loaded.state, playing: root.scRemoteBusy(d),
				title: String(p.title.string || ""), artist: String(p.artist.string || "")})
		}
		return decks
	}
	// Engine's name for a track (file:// or net://<id>/<volume>/<path>, maybe
	// percent-encoded), decoded and in NFC like the requested path.
	function scRemoteName(name) {
		let s = String(name || "")
		try { s = decodeURIComponent(s) } catch (err) {}
		if (s.normalize) s = s.normalize("NFC")
		return s
	}
	// Engine's own "Lock Playing Deck" preference, read as stock QML reads it:
	// true for "On", false for "Off", null for anything else (not reported). Only Engine can refuse
	// a load that lands after the DJ pressed play: the load runs asynchronously.
	function scRemoteLock() {
		const t = root.scTr("/Client/Preferences/Profile/Application/LockPlayingDeck")
		const v = t ? String(t.string || "") : ""
		return v === "On" ? true : v === "Off" ? false : null
	}
	function scRemoteReport(id, status, reason) {
		scRemoteUpdates = scRemoteUpdates.concat([{id: id, status: status, reason: reason || ""}])
	}
	// The track Engine names on deck d as Engine names it (in NFC), "" when the deck is empty.
	function scRemoteHeld(d) {
		const p = root.scShadowProperties(d)
		const s = p.loaded.state ? String(p.net.string || p.uri.string || "") : ""
		return s.normalize ? s.normalize("NFC") : s
	}
	// Confirmation: the deck's track, as named or decoded (like scShadowWrong),
	// must end with "/" + the drive-relative path, and Engine must have loaded
	// since the request (fresh): the track differs from the one the deck held
	// before, or a check saw the deck empty or SongLoading set. A deck that
	// already held this very file and shows no load in between is not confirmed
	// and ends as "timeout" after 5 s. While SongLoading is set (a slow stick, a
	// long file) there is no timeout, and each poll names the request as active
	// so webui keeps it open. The deck UI stops waiting after 60 s, as the shadow loader does, so a
	// SongLoading flag that never clears does not block further loads.
	function scRemoteCheck(now) {
		const a = scRemoteActive
		if (!a) return
		const held = root.scRemoteHeld(a.deck)
		const loading = !!(root.scTr("/Engine/Deck" + a.deck + "/Track/SongLoading") || {}).state
		if (loading || held === "" || held !== a.before) a.fresh = true
		const tail = "/" + a.path
		let status = "", reason = ""
		if (a.fresh && !loading && held !== "" && (held.endsWith(tail) || root.scRemoteName(held).endsWith(tail))) status = "loaded"
		else if (held !== "" && held !== a.before && !loading) { status = "failed"; reason = "other track loaded" }
		else if (now > a.until && (!loading || now > a.until + 55000)) { status = "failed"; reason = "timeout" }
		if (!status) return
		scRemoteActive = null
		root.scRemoteReport(a.id, status, reason)
	}
	function scRemotePoll() {
		const now = Date.now()
		root.scRemoteCheck(now)
		let x = scRemoteXhr
		if (!x) {
			x = new XMLHttpRequest()
			x.onreadystatechange = root.scRemoteReply
			scRemoteXhr = x
		}
		if (x.readyState !== 0 && x.readyState !== 4) {
			if (now - scRemoteAt < 5000) return
			x.abort()
		}
		scRemoteSent = scRemoteSent.concat(scRemoteUpdates)
		scRemoteUpdates = []
		scRemoteAt = now
		x.open("POST", "http://127.0.0.1:8080/v1/enginex/remote-load")
		x.setRequestHeader("Content-Type", "application/json")
		// active: the request this deck still waits for, so webui keeps it "loading"
		// during a slow load instead of ending it with its 8 s backstop.
		x.send(JSON.stringify({decks: root.scRemoteDecks(), lockPlayingDeck: root.scRemoteLock(), updates: scRemoteSent,
			active: scRemoteActive ? scRemoteActive.id : ""}))
	}
	function scRemoteReply() {
		const x = scRemoteXhr
		if (!x || x.readyState !== 4) return
		if (x.status !== 200) return // scRemoteSent goes out again with the next poll
		scRemoteSent = []
		let req = null
		try { req = JSON.parse(x.responseText).request } catch (err) {}
		if (req && req.id && root.scRemoteLoad) root.scRemoteExecute(req)
	}
	function scRemoteExecute(req) {
		const deck = parseInt(req.deck)
		if (scRemoteActive) { root.scRemoteReport(req.id, "rejected", "busy"); return }
		if (!(deck >= 1 && deck <= 4) || !req.file || !req.path) { root.scRemoteReport(req.id, "failed", "bad request"); return }
		if (!root.scRemoteLocal(deck)) { root.scRemoteReport(req.id, "rejected", "deck locked"); return }
		const ps = root.scTr("/Engine/Deck" + deck + "/PlayState")
		const load = root.scTr("/Client/Librarian/AddToDatabaseAndLoadToDeck" + deck)
		if (!ps || !load) { root.scRemoteReport(req.id, "failed", "deck unavailable"); return }
		if (ps.state || root.scRemoteBusy(deck)) { root.scRemoteReport(req.id, "rejected", "deck playing"); return }
		// Without Engine's lock, play pressed while Engine loads would swap the playing track.
		// Unknown counts as off: the load goes ahead only while the deck reads On.
		const lock = root.scRemoteLock()
		if (lock !== true) { root.scRemoteReport(req.id, "rejected", lock === false ? "lock playing deck is off" : "lock playing deck unknown"); return }
		const before = root.scRemoteHeld(deck)
		// encodeURI keeps "#" and "?": in a file name they would start a fragment or query.
		load.url = "file://" + encodeURI(req.file).replace(/#/g, "%23").replace(/[?]/g, "%3F")
		let path = String(req.path)
		if (path.normalize) path = path.normalize("NFC")
		scRemoteActive = {id: req.id, deck: deck, file: String(req.file), path: path, until: Date.now() + 5000, before: before, fresh: false}
	}
	// Keep Engine's own Stems list in the library sidebar (the hook enables it on JP07)
	// and its Performance Pads bar on screen.
	Timer {
		interval: 2000; running: true
		onTriggered: {
			for (const path of ["/Client/Preferences/Profile/Application/ShowStemsList", "/GUI/PadsViewEnabled"]) {
				const p = Planck.getProperty(path)
				if (p && p.translator && !p.translator.state) p.translator.state = true
			}
			const a = Planck.getProperty("/Client/AnalyticsEnabled")
			if (a && a.translator && a.translator.state) a.translator.state = false
		}
	}
	// Engine renders Stems only for library tracks and silently skips streamed rows.
	// A streamed row dropped on the Stems list is imported by Engine itself from the
	// file stream-sync downloaded, onto a deck that is not playing, then queued.
	// Progress for a streamed row's Stems. Engine renders them from the imported
	// local copy and shows that render on the copy's own row only, so the row
	// that was tapped and the "Stems not ready" row of the service's Stems list
	// said nothing for minutes. scStemRows marks the gateway ids of those two
	// rows: "wait" while the file is downloaded and imported, "fail" when it
	// could not be downloaded, then the track's place (1, 2, ...) in this run of
	// Engine's render queue. The track list draws Engine's own queued icon,
	// spinner, progress bar and percentage on them from Engine's own queue
	// counters. Nothing is polled.
	//
	// Engine's queue runs in order: totalRenderStemsQueueCount is how many
	// tracks this run has taken, renderStemsQueueCount how many are left, the
	// one being rendered included (left deck: 1/1 while one track rendered, 0/0
	// after). Places up to scStemDone are over (rendered or failed) and show
	// nothing, the next one is rendered, later ones wait. The two counters are
	// read together once Engine is done (scStemSettle, Qt.callLater). A reading
	// in which the run's size did not change counts finished tracks at once; one
	// in which it changed counts them once it has held for a moment
	// (scStemSteady), so one counter published before the other never ends a
	// row, and a track that ended while another was added is still counted.
	//
	// Engine names each track it queues (enqueueTrackRenderJob: "<library>/<track
	// id> <library uuid>"), after both counters have grown. Only that makes a
	// streamed track placed: the queue can also grow for a local track queued in
	// the same moment. Its place is the run's size then. A refusal names no track,
	// so one streamed track at a time is handed over (scStemClaim) and the others
	// wait in scStemNext until Engine has answered it. Engine answers every
	// startRenderTracks, also a refusal (sandbox: an unknown id, counters
	// unchanged). An answer that left both counters as they were: refused, no
	// place. Any other answer (another track queued or ended) is not this one's:
	// its counters become the new reference. A track later named as queued gets
	// its place even so (scStemAsked).
	property var scStemRows: ({})
	property var scStemAsked: ({}) // handed over, not named as queued yet: track id -> rows
	property var scStemClaim: null // handed over, not answered yet: {id, total, left, heard}
	property var scStemNext: [] // waiting to be handed over: {id, rows}
	property int scStemHeard: 0 // Engine's queue answers so far
	property int scStemDone: 0 // tracks of this run that are over
	property int scStemSize: 0 // the run's size at the last reading
	readonly property var scStemQueue: Planck.librarianController.stemsQueueManager || null
	readonly property int scStemTotal: scStemQueue ? scStemQueue.totalRenderStemsQueueCount : 0
	readonly property int scStemCount: scStemQueue ? scStemQueue.renderStemsQueueCount : 0
	readonly property bool scStemRendering: scStemTotal > 0
	readonly property real scStemProgress: scStemRendering ? (scStemQueue.renderProgress || 0) : 0
	// Engine's progress is one number for its whole queue (left deck, two tracks:
	// the first ended at 50 %). The track being rendered has done the rest.
	readonly property real scStemOwn: scStemRendering ? Math.max(0, Math.min(1, scStemProgress * scStemTotal - scStemDone)) : 0
	// A streamed row's Stems are in Engine's queue: rendered now, or waiting in it.
	readonly property bool scStemStreamed: Object.keys(scStemRows).some(id => scStemRows[id] >= 1 && scStemPlace(scStemRows[id], scStemTotal, scStemDone) !== "")
	property var scStemSeen: null // when and where the rendering track's progress was first seen
	property string scStemLeft: ""
	property var scStemFailAt: ({})
	function scStemMark(ids, mark) {
		const rows = Object.assign({}, scStemRows)
		for (const id of ids) {
			if (!id) continue
			if (mark) rows[id] = mark
			else delete rows[id]
			if (mark === "fail") scStemFailAt[id] = Date.now()
			else delete scStemFailAt[id]
		}
		scStemRows = rows
	}
	function scStemFailSweep() {
		const now = Date.now()
		const expired = []
		let next = null
		for (const id of Object.keys(scStemFailAt)) {
			if (now - scStemFailAt[id] >= 10000) expired.push(id)
			else if (next === null || scStemFailAt[id] < next) next = scStemFailAt[id]
		}
		if (expired.length) scStemMark(expired, "")
		if (next !== null) {
			scStemFailed.interval = Math.max(1, 10000 - (now - next))
			scStemFailed.restart()
		} else {
			scStemFailed.interval = 10000
		}
	}
	// A streamed track's Stems for Engine's queue, `rows` its marked rows.
	function scStemHand(id, rows) {
		scStemNext = scStemNext.concat([{id: String(id), rows: rows}])
		scStemSend()
	}
	function scStemSend() {
		if (scStemClaim || !scStemNext.length || !scStemQueue) return
		const next = scStemNext[0]
		scStemNext = scStemNext.slice(1)
		// Read before Engine can change them: it may answer inside the call.
		const total = scStemQueue.totalRenderStemsQueueCount || 0, left = scStemQueue.renderStemsQueueCount || 0
		scStemAsked[next.id] = next.rows
		scStemClaim = {id: next.id, total: total, left: left, heard: scStemHeard}
		scStemQueue.startRenderTracks(next.id)
		scStemRefused.restart()
		Qt.callLater(scStemSettle)
	}
	Connections {
		target: root.scStemQueue
		function onRenderStemsQueueChanged() {
			root.scStemHeard++
			Qt.callLater(root.scStemSettle)
		}
		function onEnqueueTrackRenderJob(track) { root.scStemQueued(String(track)) }
	}
	// Our tracks are imported into the internal library (scStemImport).
	function scStemQueued(track) {
		const lib = "/data/AppDataUser/AIR Music Technology/Engine/Engine Library/"
		const id = track.indexOf(lib) === 0 ? (/^\d+/.exec(track.slice(lib.length)) || [""])[0] : ""
		if (!(id in scStemAsked)) return
		scStemMark(scStemAsked[id], scStemQueue.totalRenderStemsQueueCount || 1)
		delete scStemAsked[id]
		if (scStemClaim && scStemClaim.id === id) {
			scStemClaim = null
			Qt.callLater(scStemSend)
		}
	}
	// Reads Engine's two counters together, after Engine has updated both.
	function scStemSettle() {
		const total = scStemTotal, left = scStemCount
		if (!(total > 0)) {
			// The queue is empty: every place of the run is over (rendered, cleared or
			// failed). A track not placed yet counts from an empty queue.
			scStemMark(Object.keys(scStemRows).filter(id => scStemRows[id] >= 1), "")
			scStemDone = 0
			scStemSize = 0
		} else {
			if (total === scStemSize) scStemFinished(total, left)
			else if (total - left > scStemDone) scStemSteady.restart()
			scStemSize = total
		}
		const c = scStemClaim
		if (!c || scStemHeard === c.heard) return // not answered yet
		if (total !== c.total || left !== c.left) {
			// Another track's answer: wait for this one's against the new counters.
			scStemClaim = {id: c.id, total: total, left: left, heard: scStemHeard}
			return
		}
		scStemMark(scStemAsked[c.id] || [], "")
		scStemClaim = null
		scStemSend()
	}
	// Finished tracks of the run from a reading of both counters.
	function scStemFinished(total, left) {
		if (left >= 0 && left <= total && total - left > scStemDone) scStemDone = total - left
	}
	// A reading in which the run grew has held: count what ended in it.
	Timer {
		id: scStemSteady
		interval: 1000
		onTriggered: if (root.scStemTotal === root.scStemSize) root.scStemFinished(root.scStemTotal, root.scStemCount)
	}
	onScStemTotalChanged: Qt.callLater(scStemSettle)
	// What a mark means now: "" (nothing, or its track is over), "wait", "render" or
	// "fail" (the file could not be downloaded).
	function scStemPlace(mark, total, done) {
		if (mark === "wait" || mark === "fail") return mark
		if (!(mark >= 1) || !(total > 0) || mark <= done) return ""
		return mark === done + 1 ? "render" : "wait"
	}
	// A track list row's state, by Engine's id for the row.
	function scStemState(uid) {
		const rows = scStemRows, total = scStemTotal, done = scStemDone
		if (!uid || !Object.keys(rows).length) return ""
		const m = /uri=streaming:\/\/TIDAL\/Track\/(\d+)/.exec(Planck.librarianController.collectionController.getTrackUrisFromUniversalIds([uid]) || "")
		return m ? scStemPlace(rows[m[1]], total, done) : ""
	}
	// What is left at the speed seen so far; nothing before 10 s and 1 % of it.
	function scStemEta(done, seconds, left) {
		if (!(done >= 0.01) || !(seconds >= 10)) return ""
		const minutes = Math.round(left * seconds / done / 60)
		return minutes < 1 ? scT("<1 min") : scT("~%1 min").arg(minutes)
	}
	// The length cell of such a row: the rendering track's own percentage and time left.
	function scStemText(state, progress, left) {
		if (state === "fail") return scT("Download failed")
		if (state !== "render" || !(progress >= 0)) return scT("Stems") + "…"
		return Math.round(progress * 100) + "%" + (left ? " · " + left : "")
	}
	onScStemOwnChanged: {
		const p = scStemOwn, now = Date.now()
		if (!(p > 0)) { scStemSeen = null; scStemLeft = ""; return }
		if (!scStemSeen || p < scStemSeen.p) { scStemSeen = {t: now, p: p, step: -1}; scStemLeft = "" }
		else scStemLeft = scStemEta(p - scStemSeen.p, (now - scStemSeen.t) / 1000, 1 - p)
		const step = Math.floor(p * 4) // one journal line per quarter
		if (step !== scStemSeen.step) { scStemSeen.step = step; console.warn("EngineX stems progress=" + Math.round(p * 100) + "% left=" + scStemLeft) }
	}
	// One journal line per change of the queue: what Engine reported, and the places.
	onScStemCountChanged: {
		console.warn("EngineX stems queue=" + scStemCount + "/" + scStemTotal + " progress=" + Math.round(scStemProgress * 100) + "% rows=" + JSON.stringify(scStemRows))
		Qt.callLater(scStemSettle)
	}
	onScStemRenderingChanged: console.warn("EngineX stems step=" + (scStemRendering ? "render" : "idle") + " queue=" + scStemCount + "/" + scStemTotal + " rows=" + Object.keys(scStemRows).length)
	// The tapped row says the download failed for a while, then shows its length again.
	Timer {
		id: scStemFailed
		interval: 10000
		onTriggered: root.scStemFailSweep()
	}
	// No answer from Engine at all: the rows stop waiting, the next track goes.
	Timer {
		id: scStemRefused
		interval: 30000
		onTriggered: {
			if (root.scStemClaim) root.scStemMark(root.scStemAsked[root.scStemClaim.id] || [], "")
			root.scStemClaim = null
			root.scStemSend()
		}
	}
	function scStemStream(uid) {
		const lib = Planck.librarianController.collectionController
		const m = /uri=streaming:\/\/TIDAL\/Track\/(\d+)/.exec(lib.getTrackUrisFromUniversalIds([uid]) || "")
		if (!m) return false
		const deck = root.scDeckList().slice().reverse().find(d => !root.scDeckLocked(d) && !Planck.getProperty("/Engine/Deck%1/PlayState".arg(d)).translator.state)
		// Every deck is playing: playback is never interrupted for the import, so
		// nothing is started. The swipe says so where it would have said "Stems".
		if (!deck) { console.warn("EngineX stems step=busy"); return "busy" }
		const gid = m[1]
		root.scStemMark([gid], "wait")
		const x = new XMLHttpRequest()
		x.open("GET", "http://127.0.0.1:8080/v1/enginex/stems/source?id=" + gid)
		x.onreadystatechange = function() {
			if (x.readyState !== 4) return
			// The service gave no full file (a NetEase track this account only previews,
			// no match, no network): say so on the row instead of dropping the tap.
			if (x.status !== 200) {
				console.warn("EngineX stems step=source-failed status=" + x.status)
				root.scStemMark([gid], "fail")
				if (!scStemFailed.running) { scStemFailed.interval = 10000; scStemFailed.restart() }
				return
			}
			if (Planck.getProperty("/Engine/Deck%1/PlayState".arg(deck)).translator.state) { root.scStemMark([gid], ""); return } // started playing while we waited
			const reply = JSON.parse(x.responseText)
			const url = "file://" + encodeURI(reply.path)
			// Engine imports a file only through a deck load, so load it on an empty deck
			// and eject it again once the Stems render is queued (scStemUnload).
			const song = Planck.getProperty("/Engine/Deck%1/Track/SongLoaded".arg(deck))
			scStemUnload.deck = deck
			scStemUnload.armed = !(song && song.translator && song.translator.state)
			Planck.getProperty("/Client/Librarian/AddToDatabaseAndLoadToDeck%1".arg(deck)).translator.url = url
			// One import at a time: an earlier one this replaces is not rendered.
			if (scStemImport.running && scStemImport.rows.indexOf(gid) < 0) root.scStemMark(scStemImport.rows, "")
			scStemImport.rows = [gid, reply.row ? String(reply.row) : ""]
			root.scStemMark(scStemImport.rows, "wait")
			scStemImport.url = url
			scStemImport.path = reply.path
			scStemImport.tries = 20
			scStemImport.restart()
		}
		x.send()
		return true
	}
	// The import lands in the internal m.db, but while a streaming collection is open
	// collectionController is that collection and cannot see it. So the gateway looks
	// the id up by file name; the controller scan (ids 1-2000) is only the fallback.
	Timer {
		id: scStemImport
		property string url: ""
		property string path: ""
		property int tries: 0
		property var trackIds: null
		property var rows: [] // the gateway ids of the rows this import is for (root.scStemRows)
		interval: 500; repeat: true
		function render(id) {
			if (!running) return // a slower reply after the render already started
			root.scStemHand(id, rows)
			if (scStemUnload.armed) {
				scStemUnload.name = path.slice(path.lastIndexOf("/") + 1)
				scStemUnload.tries = 20
				scStemUnload.restart()
			}
			stop()
		}
		onTriggered: {
			if (tries-- <= 0) { root.scStemMark(rows, ""); stop(); return } // Engine did not import the file
			const x = new XMLHttpRequest()
			x.open("GET", "http://127.0.0.1:8080/v1/enginex/stems/track-id?path=" + encodeURIComponent(path))
			x.onreadystatechange = function() {
				if (x.readyState !== 4 || x.status !== 200) return
				const r = JSON.parse(x.responseText)
				if (r.trackId > 0) render(r.trackId)
			}
			x.send()
			if (!trackIds) trackIds = Array.from({ length: 2000 }, (_, i) => i + 1)
			const lines = (Planck.librarianController.collectionController.getTrackUrisFromUniversalIds(trackIds) || "").split("\n")
			const hit = lines.find(l => l.indexOf(encodeURI(path.replace("/data/", "/")) + "?") >= 0)
			const id = hit && /[?&]trackId=(\d+)/.exec(hit)
			if (id) render(id[1])
		}
	}
	// Ejects the deck that scStemStream loaded only to get the file into the library,
	// but only while it still holds that file and is not playing.
	// shortcut: one pending import at a time; a second Stems tap re-arms the same deck.
	Timer {
		id: scStemUnload
		property int deck: 0
		property bool armed: false
		property string name: ""
		property int tries: 0
		interval: 500; repeat: true
		onTriggered: {
			if (--tries <= 0 || !armed) { stop(); return }
			const song = Planck.getProperty("/Engine/Deck%1/Track/SongLoaded".arg(deck))
			const uri = Planck.getProperty("/Engine/Deck%1/Track/TrackUri".arg(deck))
			if (!song.translator.state || !uri.translator) return
			let u = uri.translator.string
			try { u = decodeURIComponent(u) } catch (e) { }
			if (u.indexOf(name) < 0) return
			if (!Planck.getProperty("/Engine/Deck%1/PlayState".arg(deck)).translator.state)
				Planck.getProperty("/Engine/Deck%1/Track/Unload".arg(deck)).translator.state = true
			armed = false
			stop()
		}
	}
	Instantiator {
		model: root.scDeckList()
		delegate: QtObject {
			readonly property int deckIdx: parseInt(modelData)
			// Pads stay in Engine's own mode (HOT CUE) when a track loads (#71): they
			// used to jump to STEMS for every stemmed track, which is every track.
			readonly property QObjProperty pUri: Planck.getProperty("/Engine/Deck%1/Track/TrackUri".arg(deckIdx))
			readonly property string uri: pUri && pUri.translator ? pUri.translator.string : ""
			onUriChanged: root.scSwapStemmed(deckIdx, uri)
		}
	}
	// A streamed row with a stemmed local copy (the services' own Stems lists)
	// is swapped for that copy as it loads, so the deck has its Stems. Engine's
	// own import finds the track it already imported; a playing deck is left alone.
	function scSwapStemmed(deck, uri) {
		// Every URI change (a load, an unload, the same track again) is a new load of the deck: an answer to an older one is dropped (#305).
		const load = root.scLoadSeq[deck] = (root.scLoadSeq[deck] || 0) + 1
		const m = /^streaming:\/\/TIDAL\/Track\/(\d+)$/.exec(uri)
		const slot = root.scScope || "tidal" // what the slot's backend is as this track loads
		// Real TIDAL's tracks: a gateway track of the same number is not this one. The scope must really be tidal: with no scope selected
		// (TIDAL disabled in Sources keeps the pairing) the gateway can still be what plays, and "tidal" above is only the mark's default.
		const real = root.scScope === "tidal" && root.scTidalLoggedIn
		root.scNoteService(deck, m ? slot : "") // the last track's service must not outlive it
		if (!m) return
		const x = new XMLHttpRequest()
		x.open("GET", "http://127.0.0.1:8080/v1/enginex/stems/local?id=" + m[1])
		x.onreadystatechange = function() {
			if (x.readyState !== 4 || root.scLoadSeq[deck] !== load) return
			const cur = Planck.getProperty("/Engine/Deck%1/Track/TrackUri".arg(deck)) // the deck may have no listener (four-deck roles) while its track changes
			if (!cur || !cur.translator || cur.translator.string !== uri) return
			if (!real) root.scNoteService(deck, root.scServiceOf(x) || slot) // 404 (no stemmed copy) names the service too
			if (x.status !== 200 || real || Planck.getProperty("/Engine/Deck%1/PlayState".arg(deck)).translator.state) return
			Planck.getProperty("/Client/Librarian/AddToDatabaseAndLoadToDeck%1".arg(deck)).translator.url = "file://" + encodeURI(JSON.parse(x.responseText).path)
		}
		x.send()
	}
	Instantiator {
		id: scProviders
		model: Planck.librarianController.streamingInterfaceController.providerModel
		delegate: QtObject {
			readonly property var tidalProvider: String(provider.name).toUpperCase() === "TIDAL" ? provider : null
			function ensure() { if (["TIDAL", "Tidal"].indexOf(provider.name) >= 0 && !provider.integrated) provider.integrated = true }
			readonly property Connections watcher: Connections {
				target: provider
				ignoreUnknownSignals: true
				function onIntegratedChanged() { ensure() }
				function onLoggedInChanged() {
					if (!tidalProvider) return
					console.warn("EngineX load step=carrier scope=" + root.scScope + " loggedIn=" + !!provider.loggedIn)
					if (!provider.loggedIn && root.scTidalLogoutPending) {
						root.scTidalLogoutPending = false
						if (root.scScope !== "tidal") root.scGatewayLogin(tidalProvider)
					}
				}
			}
			Component.onCompleted: ensure()
		}
	}

    property var scFxControllers: []
    property bool scFxMsSending: false
    property int scFxMsRequest: 0
    Timer { id: scFxMsTimeout; interval: 2000; onTriggered: root.scFxMsExpire() }
    function scFxMsExpire() {
        ++scFxMsRequest
        scFxMsSending = false; scFxMsWanted = -1; scFxMsSent = -1
    }
    property int scFxMsWanted: -1
    property int scFxMsSent: -1
    function scFxMsFlush() {
        if (scFxMsSending) return
        if (scFxTimeMode !== "ms") { scFxMsWanted = -1; return }
        if (scFxMsWanted < 10) return
        const ms = scFxMsWanted
        scFxMsWanted = -1; scFxMsSent = ms; scFxMsSending = true
        const request = ++scFxMsRequest
        scFxMsTimeout.restart()
        scCall("fxTimeMs=" + ms, function() {
            if (request !== scFxMsRequest) return
            scFxMsTimeout.stop()
            scFxMsSending = false; scFxMsSent = -1
            if (scFxMsWanted === scFxTimeMs) scFxMsWanted = -1
            scFxMsFlush()
        })
    }
    function scFxMsSet(ms) {
        scFxMsWanted = ms
        scFxMsFlush()
    }
    function scFxMsController(parameter) {
        if (scFxTimeMode !== "ms" || !parameter) return null
        for (let i = 0; i < scFxControllers.length; ++i) {
            const c = scFxControllers[i]
            if (!c || !c.djFxView || c.scFxBusy) continue
            const mode = c.scFxSelected - c.scFxStock.length + 1
            if ((mode === 1 || mode === 2 || mode === 4) && c.djFxView.variantParameters[0] === parameter) return c
        }
        return null
    }
    function scFxMsStep(parameter, delta) {
        if (!scFxMsController(parameter)) return false
        const base = scFxMsWanted >= 10 ? scFxMsWanted : (scFxMsSending ? scFxMsSent : scFxTimeMs)
        scFxMsSet(Math.max(10, Math.min(4000, base + delta * 10)))
        return true
    }
    function scFxMsKnob(parameter) {
        if (!scFxMsController(parameter)) return
        // The verified native Rate dispatcher has exactly eleven positions.
        const rates = [1/16, 1/8, 1/4, 1/2, 3/4, 1, 2, 4, 8, 16, 32]
        const milliseconds = [10, 18, 33, 60, 110, 200, 364, 663, 1207, 2197, 4000]
        const index = rates.indexOf(parameter.value)
        if (index >= 0) scFxMsSet(milliseconds[index])
    }
    Repeater {
        model: root.scFxSelectorAvailable ? 6 : 0
        delegate: Item {
            id: scCtrl
            width: 0; height: 0; visible: false

    // Scripted actions cross QQmlEngine/context boundaries through Planck.
    readonly property int scFxUnit: index + 1
    property var djFxView: null
    readonly property string scFxPath: Config.audio.fx.sendEffectSlots > 0
        ? "/Engine/Mixer/DJFxUnit" + scFxUnit + "/"
        : "/Engine/Mixer/Channel" + (scFxUnit - 2) + "/DJFx/"
    readonly property var scFxType: Planck.getProperty(scFxPath + "Type")
    readonly property string scFxTypeName: scFxType && scFxType.translator ? scFxType.translator.string : ""
    onScFxTypeNameChanged: {
        if (scFxSelected >= 0 && !scFxBusy && scFxTypeName !== "Flanger") {
            scFxSelected = -1; scFxIndex = djFxView ? djFxView.selectionIndex : -1
            scFxPublishIndex()
            root.scCall("fxUnit=" + scFxUnit + "&fxMode=0")
        }
    }
    Connections {
        target: scCtrl.djFxView
        function onSelectionIndexChanged() {
            if (scCtrl.djFxView && scCtrl.scFxSelected < 0 && !scCtrl.scFxBusy && !scCtrl.scFxBrowsing) {
                scCtrl.scFxIndex = scCtrl.djFxView.selectionIndex
                scCtrl.scFxPublishIndex()
            }
        }
        function onSelectionPopoutVisibleChanged() {
            if (scCtrl.djFxView && !scCtrl.djFxView.selectionPopoutVisible) {
                scFxAutoCommit.stop()
                scCtrl.scFxBrowsing = false
                scCtrl.scFxIndex = scCtrl.scFxSelected
                scCtrl.scFxPublishIndex()
            }
        }
    }
    readonly property string scFxBus: "EngineXFx" + scFxUnit
    readonly property var scFxProps: [
        Planck.createProperty(scFxBus + "Plus", false, 3),
        Planck.createProperty(scFxBus + "Minus", false, 3),
        Planck.createProperty(scFxBus + "Accept", false, 3),
        Planck.createProperty(scFxBus + "Ready", false, 1),
        Planck.createProperty(scFxBus + "Index", 0.0, 0)]
    readonly property var scFxReady: scFxProps && Planck.getProperty("/GUI/Scripted/" + scFxBus + "Ready")
    readonly property var scFxIndexProp: scFxProps && Planck.getProperty("/GUI/Scripted/" + scFxBus + "Index")
    function scFxPublishIndex() {
        if (scFxIndexProp && scFxIndexProp.translator) {
            const idx = scFxIndex >= 0 ? scFxIndex : (scFxSelected >= 0 ? scFxSelected : (djFxView ? djFxView.selectionIndex : -1))
            scFxIndexProp.translator.value = idx >= 0 ? (idx + 1) / 32.0 : 0.0
        }
    }
    readonly property var scFxStock: djFxView ? Array.from(djFxView.effectsNames) : []
    readonly property bool scFxEnabled: !!root.scFxSelectorAvailable && scFxStock.indexOf("Flanger") >= 0
    readonly property var scFxNames: scFxEnabled ? scFxStock.concat([
        "Spiral (PX)", "Pitch Echo (PX)", "Slip Roll (PX)", "Dub Echo (PX)", "Space (PX)", "Jet Flanger (PX)"]) : scFxStock
    readonly property var scFxTimeParameter: djFxView && djFxView.variantParameters.length ? djFxView.variantParameters[0] : null
    Connections {
        target: scCtrl.scFxTimeParameter
        function onValueChanged() { root.scFxMsKnob(scCtrl.scFxTimeParameter) }
    }
    property int scFxIndex: -1
    property int scFxSelected: -1
    property int scFxRequest: 0
    property bool scFxBusy: false
    property bool scFxBrowsing: false
    property int scFxQueued: -1
    Timer {
        interval: 2000; running: scCtrl.scFxBusy
        onTriggered: {
            ++scCtrl.scFxRequest
            scCtrl.scFxBusy = false; scCtrl.scFxQueued = -1
            scCtrl.scFxIndex = scCtrl.scFxSelected
            scCtrl.scFxPublishIndex()
        }
    }
    Timer {
        id: scFxAutoCommit
        interval: 600
        onTriggered: {
            if (scCtrl.scFxBrowsing && scCtrl.scFxIndex >= 0) {
                scCtrl.scFxAccept(scCtrl.scFxIndex)
            }
        }
    }
    function scFxStopAutoCommit() { scFxAutoCommit.stop() }
    function scFxSetReady() {
        if (scFxReady && scFxReady.translator) scFxReady.translator.state = scFxEnabled
    }
    onScFxEnabledChanged: scFxSetReady()
    Component.onCompleted: {
        const next = root.scFxControllers.slice(); next[index] = scCtrl
        root.scFxControllers = next
        scFxSetReady()
    }
    Component.onDestruction: {
        if (scFxHandshakePhase && scFxMix && scFxMix.translator) scFxMix.translator.value = scFxSavedWet
        if (scFxReady && scFxReady.translator) scFxReady.translator.state = false
    }
    function scFxTurn(delta) {
        if (!scFxEnabled || !djFxView) return
        let at = scFxIndex >= 0 ? scFxIndex : (scFxSelected >= 0 ? scFxSelected : djFxView.selectionIndex)
        const next = Math.max(0, Math.min(scFxNames.length - 1, at + delta))
        if (next === at) return
        scFxIndex = next
        scFxPublishIndex()
        scFxBrowsing = true
        if (djFxView) djFxView.selecting()
        scFxAutoCommit.restart()
    }
    function scFxAccept(index) {
        if (!djFxView || index < 0 || index >= scFxNames.length) return
        scFxAutoCommit.stop()
        if (!scFxEnabled) { djFxView.selectEffect(index); return }
        const mode = index >= scFxStock.length ? index - scFxStock.length + 1 : 0
        if (!mode && scFxSelected < 0) {
            scFxIndex = index
            scFxSelected = -1
            scFxBrowsing = false
            scFxPublishIndex()
            djFxView.selectEffect(index)
            djFxView.abortSelecting()
            return
        }
        if (scFxBusy) { scFxQueued = index; return }
        const request = ++scFxRequest
        scFxIndex = index
        scFxBusy = true
        scFxPublishIndex()
        // The hook acknowledgement is a barrier: mapping ALWAYS precedes Type.
        root.scCall("fxUnit=" + scFxUnit + "&fxMode=" + mode, function(reply) {
            if (request !== scFxRequest || !djFxView) {
                if (scFxQueued >= 0) scFxFinish()
                return
            }
            scFxSelected = mode ? index : -1
            scFxBrowsing = false
            scFxPublishIndex()
            if (!mode || reply.fxBind) djFxView.selectEffect(mode ? scFxStock.indexOf("Flanger") : index)
            if (mode && reply.fxBind) {
                scFxMix = Planck.getProperty(scFxPath + "Mix")
                if (!scFxMix || !scFxMix.translator) { scFxBusy = false; return }
                scFxSavedWet = scFxMix.translator.value
                scFxChallengeB = reply.fxChallengeB
                scFxMix.translator.value = reply.fxChallengeA
                scFxHandshakePhase = 1
                scFxHandshake.start()
            } else scFxFinish()
            djFxView.abortSelecting()
        })
    }
    property var scFxMix: null
    property real scFxSavedWet: 0
    property real scFxChallengeB: 0
    property int scFxHandshakePhase: 0
    Connections {
        target: scCtrl.scFxMix ? scCtrl.scFxMix.translator : null
        function onValueChanged() {
            const value = target.value
            if (scCtrl.scFxHandshakePhase && (value === 0 || value > 0.0001)) scCtrl.scFxSavedWet = value
        }
    }
    Timer {
        id: scFxHandshake
        interval: 40; repeat: true
        onTriggered: {
            if (!scCtrl.scFxMix || !scCtrl.scFxMix.translator) { stop(); scCtrl.scFxFinish(); return }
            if (scCtrl.scFxHandshakePhase === 1) {
                scCtrl.scFxMix.translator.value = scCtrl.scFxChallengeB
                scCtrl.scFxHandshakePhase = 2
            } else {
                scCtrl.scFxMix.translator.value = scCtrl.scFxSavedWet
                stop(); scCtrl.scFxFinish()
            }
        }
    }
    function scFxFinish() {
        scFxHandshakePhase = 0
        scFxBusy = false
        if (scFxQueued >= 0) { const next = scFxQueued; scFxQueued = -1; scFxAccept(next) }
    }
    ActionTranslatorStateChangeNotifier {
        prop: scCtrl.scFxProps && Planck.getProperty("/GUI/Scripted/" + scCtrl.scFxBus + "Plus")
        enabled: scCtrl.scFxEnabled
        onChanged: scCtrl.scFxTurn(1)
    }
    ActionTranslatorStateChangeNotifier {
        prop: scCtrl.scFxProps && Planck.getProperty("/GUI/Scripted/" + scCtrl.scFxBus + "Minus")
        enabled: scCtrl.scFxEnabled
        onChanged: scCtrl.scFxTurn(-1)
    }
    ActionTranslatorStateChangeNotifier {
        prop: scCtrl.scFxProps && Planck.getProperty("/GUI/Scripted/" + scCtrl.scFxBus + "Accept")
        enabled: scCtrl.scFxEnabled
        onChanged: {
            if (!scCtrl.djFxView) return
            scFxAutoCommit.stop()
            if (!scCtrl.djFxView.selectionPopoutVisible) {
                if (scCtrl.scFxIndex < 0) scCtrl.scFxIndex = scCtrl.scFxSelected >= 0 ? scCtrl.scFxSelected : scCtrl.djFxView.selectionIndex
                scCtrl.scFxBrowsing = true
                scCtrl.scFxPublishIndex()
                scCtrl.djFxView.selecting()
            } else if (scCtrl.scFxIndex >= 0) scCtrl.scFxAccept(scCtrl.scFxIndex)
        }
    }

        }
    }
    // T7: local screen consent and the stock native profile loader.
    property var scCopyState: ({peers: [], nativeTypes: {}, operation: {}})
    property var scCopyRequests: []
    property bool scCopyStatusBusy: false
    property bool scCopyPeerBusy: false
    property bool scCopyPreviewAsked: false
    property string scCopySeenIncoming: ""
    property string scCopySeenDone: ""
    property string scCopyNativeID: ""
    property int scCopyLoadStage: 0
    property double scCopyLoadDeadline: 0
    property bool scCopyUSBLoading: false
    property bool scCopyReturning: false
    property double scCopyReturnUntil: 0
    property string scCopySaveDrive: ""
    property string scCopyClearedUSBID: ""
    property double scCopyLoadStarted: 0
    Repeater {
        id: scCopySources
        model: Planck.librarianController ? Planck.librarianController.browserSourceControllerPtr().connectedSourceModel() : null
        delegate: Item { property string label: String(model.name || "") }
    }
    function scCopyEscape(text) {
        return String(text || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\n/g, "<br>")
    }
    function scCopyNotice(message) {
        PlanckGUI.views.prompts.post({title: scT("Settings copy"), message: scCopyEscape(scT(message)), options: Prompt.Ok})
    }
    function scCopyRequest(action, fields, done) {
        const x = new XMLHttpRequest()
        const request = {x: x, at: Date.now(), done: false, callback: done}
        scCopyRequests.push(request)
        x.onreadystatechange = function() {
            if (x.readyState !== 4 || request.done) return
            request.done = true
            let value = null
            try { value = JSON.parse(x.responseText) } catch (e) {}
            if (done) done(x.status === 200 ? value : null, value && value.error ? String(value.error) : scT("Settings request failed"))
        }
        x.open(action ? "POST" : "GET", "http://127.0.0.1:8080/v1/enginex/settings-copy")
        if (action) {
            x.setRequestHeader("Content-Type", "application/json")
            x.setRequestHeader("Authorization", "Bearer " + root.scAccessCode)
            const body = fields || {}; body.action = action
            x.send(JSON.stringify(body))
        } else x.send()
    }
    function scCopyCapture() {
        const values = {}, entries = {}, types = scCopyState.nativeTypes || {}
        const motor = Config.device.hasMotorizedPlatters === true
        for (const key of Object.keys(types)) {
            if (!motor && ["MotorizedPlatterTorque", "TrackSpeed", "TurntableMode"].indexOf(key) >= 0) continue
            const p = Planck.getProperty("/Client/Preferences/Profile/Application/" + key)
            if (!p || !p.translator) continue
            const t = p.translator, kind = types[key]
            if (kind === 1) { values[key] = {type: 1, state: !!t.state}; entries[key] = [] }
            else if (kind === 4) {
                values[key] = {type: 4, string: String(t.string)}
                entries[key] = Array.from(t.entries).map(v => String(v))
            } else if (kind === 0) { values[key] = {type: 0, value: Number(t.unnormalized)}; entries[key] = [] }
        }
        const identity = {}
        const player = Planck.getProperty("/Client/Preferences/Player")
        if (player && player.translator) identity.Player = player.translator.index
        for (const key of ["Name", "Product", "PlayerColor1A", "PlayerColor1B", "PlayerColor2A", "PlayerColor2B", "PlayerColor3A", "PlayerColor3B", "PlayerColor4A", "PlayerColor4B"]) {
            const p = Planck.getProperty("/Client/Preferences/Profile/Application/" + key)
            if (p && p.translator) identity[key] = key.indexOf("PlayerColor") === 0 ? String(p.translator.color) : String(p.translator.string)
        }
        return {native: values, entries: entries, identity: identity}
    }
    function scCopyPlaying() {
        for (const d of root.scDeckList()) {
            const p = Planck.getProperty("/Engine/Deck" + d + "/PlayState")
            if (!p || !p.translator) return true
            if (p.translator.state) return true
        }
        return false
    }
    function scCopyCurrentDrive() { return String(Planck.librarianController.devicesController.getCurrentDevicePath() || "") }
    function scCopySelect(label) {
        const bsc = Planck.librarianController.browserSourceControllerPtr()
        for (let i = 0; i < scCopySources.count; i++) {
            if (scCopySources.itemAt(i).label === label) {
                bsc.select(bsc.connectedSourceModel().index(i, 0)); return true
            }
        }
        return false
    }
    function scCopyBegin(peer) {
        scCopyPreviewAsked = false
        scCopyRequest("begin", {peer: peer}, function(ok, error) { if (!ok) scCopyNotice(error); else scCopyNotice(scT("Approve the request on the source deck")) })
    }
    function scCopySummary(value) {
        const skipped = (value.skippedNative || []).concat(value.skippedUI || [])
        return scT("Stock preferences") + ": " + (value.native || []).length + "\n" +
               scT("EngineX settings") + ": " + (value.ui || []).length +
               (skipped.length ? "\n" + scT("Skipped settings") + ": " + skipped.join(", ") : "")
    }
    function scCopyConfirm(preview, undo, failedImport) {
        if (scCopyPlaying()) { scCopyNotice(scT("Pause playback before copying or undoing settings")); return }
        const text = (preview ? scCopySummary(preview) + "\n\n" : "") +
                     scT("Engine will restart and playback will stop.") + "\n" +
                     scT("Player number, role, colours and identity stay on this deck.")
        const prompt = PlanckGUI.views.prompts.post({title: scT(undo ? "Undo last copy" : "Copy settings"), message: scCopyEscape(text), options: Prompt.Cancel | Prompt.Ok})
        prompt.finished.connect(function(role) {
            if (role !== Prompt.AcceptRole) {
                if (!undo) scCopyRequest("cancel", {}, function() {})
                return
            }
            if (scCopyPlaying()) { scCopyNotice(scT("Pause playback before copying or undoing settings")); return }
            const body = scCopyCapture()
            body.bundleHash = preview ? preview.bundleHash : ""
            body.confirmed = true; body.playing = false; body.previousDrive = scCopyCurrentDrive()
            scCopyRequest(undo ? (failedImport ? "rollback" : "undo") : "apply", body, function(ok, error) {
                if (!ok) { scCopyRequest("cancel", {}, function() {}); scCopyNotice(error); return }
                if (scCopyPlaying()) {
                    scCopyRequest("cancel", {}, function() {})
                    scCopyNotice(scT("Pause playback before copying or undoing settings")); return
                }
                Planck.quit(QuitReasons.AnalyticsChange, true)
            })
        })
    }
    function scCopyUndo() { scCopyConfirm(null, true, !!scCopyState.rollback) }
    function scCopySourcePrompt(incoming) {
        scCopySeenIncoming = incoming.token
        const prompt = PlanckGUI.views.prompts.post({title: scT("Allow settings copy?"),
            message: scCopyEscape(scT((Math.scI18n ? Math.scI18n.t("Разрешить этой деке один раз прочитать настройки?") : "Разрешить этой деке один раз прочитать настройки?")) + "\n" + incoming.peer), options: Prompt.No | Prompt.Yes})
        prompt.finished.connect(function(role) {
            const body = role === Prompt.AcceptRole ? scCopyCapture() : {}
            body.token = incoming.token
            scCopyRequest(role === Prompt.AcceptRole ? "allow" : "deny", body, function(ok, error) { if (!ok) { scCopySeenIncoming = ""; scCopyNotice(error) } })
        })
    }
    function scCopyReceivePreview() {
        scCopyPreviewAsked = true
        scCopyRequest("preview", scCopyCapture(), function(preview, error) {
            if (!preview) { scCopyNotice(error); return }
            scCopyConfirm(preview, false, false)
        })
    }
    function scCopyFailure(message) {
        scCopyLoadStage = 0
        scCopySeenDone = scCopyNativeID
        scCopyRequest("failed", {id: scCopyNativeID, loading: !!Planck.getProperty("/Client/Preferences/Profile/LoadApplicationProfile").translator.state}, function(ok) {
            scCopyNotice(message)
            if (ok) scCopyConfirm(null, true, true)
        })
    }
    function scCopyLoadTick() {
        const op = scCopyState.operation || {}
        if (!scCopyLoadStage) return
        if (scCopyLoadStage <= 2 && Date.now() > scCopyLoadDeadline) { scCopyFailure(scT("Engine did not finish loading the profile")); return }
        const load = Planck.getProperty("/Client/Preferences/Profile/LoadApplicationProfile").translator
        if (scCopyLoadStage === 1) {
            if (scCopyPlaying()) return
            if (scCopyCurrentDrive() !== scCopyState.drive) { scCopySelect("EngineX-Settings"); return }
            load.state = true
            scCopyLoadStarted = Date.now()
            scCopyLoadStage = 2
            return
        }
        if (scCopyLoadStage === 2) {
            if (load.state || Date.now() - scCopyLoadStarted < 500) return
            scCopyLoadStage = 3
            const capture = scCopyCapture(); capture.id = scCopyNativeID
            scCopyRequest("finish", capture, function(ok, error) {
                if (scCopyLoadStage !== 3) return
                if (!ok) { scCopyFailure(error); return }
                root.scCall()
                scCopyReturning = op.operation !== "usb"
                scCopyReturnUntil = Date.now() + 3000
                if (scCopyReturning && op.previousDrive) scCopySelect(op.previousDrive.split("/").pop())
                scCopyLoadStage = 4
            })
            return
        }
        if (scCopyLoadStage === 4) {
            if (scCopyReturning) Planck.librarianController.devicesController.ejectDevice(scCopyState.drive)
            scCopyLoadStage = 0; scCopyUSBLoading = false
        }
    }
    function scCopyPoll() {
        const now = Date.now()
        for (const request of scCopyRequests) if (!request.done && now - request.at > 12000) {
            request.done = true; request.x.abort()
            if (request.callback) request.callback(null, scT("Settings request timed out"))
        }
        scCopyRequests = scCopyRequests.filter(request => !request.done)
        if (scCopyStatusBusy) return
        scCopyStatusBusy = true
        scCopyRequest("", {}, function(state) {
            scCopyStatusBusy = false
            if (!state) return
            scCopyState = state
            if (state.incoming && state.incoming.token !== scCopySeenIncoming) scCopySourcePrompt(state.incoming)
            if (state.outgoing && !scCopyPeerBusy) {
                scCopyPeerBusy = true
                scCopyRequest("poll", {}, function(ok, error) { scCopyPeerBusy = false; if (!ok) scCopyNotice(error) })
            }
            if (state.received && !scCopyPreviewAsked) scCopyReceivePreview()
            const op = state.operation || {}
            if (scCopyLoadStage > 0 && op.phase !== "load" && op.phase !== "usb-load" && op.phase !== "done") scCopyLoadStage = 0
            if ((op.phase === "load" || (op.phase === "usb-load" && scCopyUSBLoading)) && scCopyNativeID !== op.id) {
                scCopyNativeID = op.id
                scCopyLoadDeadline = Date.now() + 15000
                scCopyLoadStarted = Date.now()
                scCopyLoadStage = op.phase === "usb-load" ? 2 : 1
            }
            if (op.phase === "done" && scCopyNativeID === op.id && scCopySeenDone !== op.id) {
                scCopySeenDone = op.id
                if (op.operation === "undo" || op.operation === "rollback") scCopyNotice(scT("Previous settings restored"))
                else scCopyNotice(scT("Settings copied"))
            }
            if (op.phase === "failed" && op.operation === "usb" && scCopyClearedUSBID !== op.id && !Planck.getProperty("/Client/Preferences/Profile/LoadApplicationProfile").translator.state) {
                scCopyUSBLoading = false
                scCopyClearedUSBID = op.id
                scCopyRequest("failed", {id: op.id, loading: false}, function(ok) { if (!ok) scCopyClearedUSBID = "" })
            }
            if (op.phase === "failed" && scCopySeenDone !== op.id) { scCopySeenDone = op.id; scCopyNotice(op.error) }
        })
    }
    Timer { interval: 1000; repeat: true; running: true; onTriggered: root.scCopyPoll() }
    Timer { interval: 200; repeat: true; running: root.scCopyLoadStage > 0; onTriggered: root.scCopyLoadTick() }
    function scCopyUSBPrompt(dialog, show, finished, loadPreferences, extras) {
        const drive = scCopyCurrentDrive()
        const op = scCopyState.operation || {}
        const finish = function() { show.translator.state = false; finished.translator.state = true }
        if (op.phase === "load" || (scCopyReturning && Date.now() < scCopyReturnUntil && drive === op.previousDrive)) { finish(); return }
        const body = scCopyCapture(); body.drive = drive
        scCopyRequest("usb-preview", body, function(preview, error) {
            // Engine raised this because a drive was selected, not because the user asked for a copy: say nothing.
            if (!preview) { console.warn("settings-copy: drive profile preview failed: " + error); finish(); return }
            dialog.scCopyIncludeAvailable = !!preview.includeEngineXAvailable
            dialog.scCopyInclude = dialog.scCopyIncludeAvailable
            const prompt = PlanckGUI.views.prompts.post({id: "LoadPreferencesDialog", title: dialog.messageText,
                message: scCopyEscape(scCopySummary(preview)), options: Prompt.No | Prompt.Yes})
            prompt.extras = extras
            prompt.finished.connect(function(role) {
                if (role !== Prompt.AcceptRole) { finish(); return }
                const apply = scCopyCapture()
                apply.drive = drive; apply.includeEngineX = dialog.scCopyInclude
                apply.profileHash = preview.profileHash; apply.confirmed = true
                scCopyRequest("usb-prepare", apply, function(ok, failure) {
                    if (!ok) { finish(); scCopyNotice(failure); return }
                    scCopyUSBLoading = true
                    loadPreferences()
                    finish()
                })
            })
        })
    }
    function scCopyExportDrive() {
        const drive = scCopySaveDrive
        scCopySaveDrive = ""
        if (!drive || drive === scCopyState.drive) return
        scCopyRequest("usb-export", {drive: drive}, function(ok, error) { if (!ok) scCopyNotice(error) })
    }

	function scHarmonicSyncNeed(masterBpm, origBpm) {
		if (origBpm <= 0 || masterBpm <= 0) return 0
		const multiples = [1.0, 0.5, 2.0, 0.25, 4.0]
		let minNeed = 1e9
		for (let i = 0; i < multiples.length; i++) {
			const harmonic = origBpm * multiples[i]
			const need = Math.abs(masterBpm - harmonic) / harmonic * 100
			if (need < minNeed) minNeed = need
		}
		return minNeed
	}
	// #289 (opt-in, default off): Sync turned off while the tempo fader is still at
	// 0 % returns the deck to the track's original BPM; stock keeps the synced rate
	// after UnSync until the fader moves. Engine rewrites the effective Speed when Sync
	// engages, so the physical fader is the Speed translator's softValue (what the
	// control surface reports, stock ValueOutput's soft-takeover path). Only the centre
	// codes count. Not for the MASTER deck (decks synced to it would follow
	// the change), not for a slot this unit does not own (four-deck player mode), not
	// with no track loaded. One write, nothing delayed.
	// Runs in the GUI engine from the SyncMode change: no controller latch.
	// The fader counts as centred within 1 % of half its travel (about 82 of 16384 codes): the exact
	// centre codes alone rarely matched a real fader (#289, real decks). The controller's centre LED
	// (SpeedSlider.qml, scBpmRestoreZone there) uses the same zone.
	readonly property real scBpmRestoreZone: 0.005
	function scUnsyncRestoreBpm(d) {
		if (!scRestoreBpmOnUnsync || (scFourDeckRole !== "" && scFourDeckRole.indexOf(String(d)) < 0)) return
		const pLoaded = root.scTr("/Engine/Deck" + d + "/Track/SongLoaded"), pSync = root.scTr("/Engine/Deck" + d + "/SyncMode")
		const pMaster = root.scTr("/Engine/Deck" + d + "/DeckIsMaster"), pSpeed = root.scTr("/Engine/Deck" + d + "/Speed")
		if (!pLoaded || !pSync || !pMaster || !pSpeed || !pLoaded.state || pSync.string !== "Off" || pMaster.state) return
		// Speed is the effective rate, so at exactly 0.5 the deck already plays its own BPM.
		if (Math.abs(pSpeed.softValue - 0.5) <= scBpmRestoreZone && pSpeed.value !== 0.5) pSpeed.value = 0.5
	}
	Instantiator {
		model: root.scDeckList()
		delegate: QtObject {
			readonly property int deckIdx: parseInt(modelData)
			readonly property QObjProperty pSync: Planck.getProperty("/Engine/Deck%1/SyncMode".arg(deckIdx))
			readonly property QObjProperty pLoaded: Planck.getProperty("/Engine/Deck%1/Track/SongLoaded".arg(deckIdx))
			readonly property QObjProperty pOrigBpm: Planck.getProperty("/Engine/Deck%1/OriginalBPM".arg(deckIdx))
			readonly property QObjProperty pMasterBpm: Planck.getProperty("/Engine/Master/MasterTempo")
			readonly property QObjProperty pRange: Planck.getProperty("/Engine/Deck%1/SpeedRange".arg(deckIdx))
			property int savedRangeIndex: -1
			readonly property bool syncActive: {
				const s = pSync && pSync.translator, l = pLoaded && pLoaded.translator
				return !!(s && l && s.string !== "Off" && l.state)
			}
			readonly property real syncNeed: {
				const s = pSync && pSync.translator, l = pLoaded && pLoaded.translator, o = pOrigBpm && pOrigBpm.translator, m = pMasterBpm && pMasterBpm.translator
				if (!s || !l || !o || !m || s.string === "Off" || !l.state || !(o.unnormalized > 0) || !(m.unnormalized > 0)) return 0
				return root.scHarmonicSyncNeed(m.unnormalized, o.unnormalized)
			}
			onSyncActiveChanged: {
				const r = pRange && pRange.translator
				if (syncActive) {
					if (savedRangeIndex < 0 && r) savedRangeIndex = r.index
					if (syncNeed > 0) root.scWidenRange(deckIdx, syncNeed)
				} else {
					if (savedRangeIndex >= 0 && r) {
						r.index = savedRangeIndex
						savedRangeIndex = -1
					}
					root.scUnsyncRestoreBpm(deckIdx)
				}
			}
			onSyncNeedChanged: {
				if (syncActive) {
					const r = pRange && pRange.translator
					if (savedRangeIndex < 0 && r) savedRangeIndex = r.index
					if (syncNeed > 0) root.scWidenRange(deckIdx, syncNeed)
				}
			}
		}
	}
	function scWidenRange(deck, need) {
		const t = Planck.getProperty("/Engine/Deck%1/SpeedRange".arg(deck)).translator
		if (!t || need <= parseFloat(t.string)) return
		const i = t.entries.findIndex(e => parseFloat(e) >= need)
		t.index = i < 0 ? t.entries.length - 1 : i
	}
	// The Smart Sync tile calls this so a tap takes effect without waiting for a tempo change.
	function scWidenAll() {
		const m = Planck.getProperty("/Engine/Master/MasterTempo").translator
		for (const d of root.scDeckList()) {
			const o = Planck.getProperty("/Engine/Deck%1/OriginalBPM".arg(d)).translator
			const s = Planck.getProperty("/Engine/Deck%1/SyncMode".arg(d)).translator
			const l = Planck.getProperty("/Engine/Deck%1/Track/SongLoaded".arg(d)).translator
			if (m && o && s && l && l.state && s.string !== "Off" && o.unnormalized > 0 && m.unnormalized > 0) scWidenRange(d, scHarmonicSyncNeed(m.unnormalized, o.unnormalized))
		}
	}

	readonly property QObjProperty scZoomProp: Planck.getProperty("/Engine/Master/WaveformZoom")

	Rectangle { anchors.fill: parent; z: -1000; color: "#000000" } // UI Scale: no window colour round the edges

	Connections {
		target: planckQuickView
        enabled: Planck.hasCommandLineArgument("traceActiveFocusItem")
        function onActiveFocusItemChanged() {
            console.info("ActiveFocusItem:", planckQuickView.activeFocusItem)
            console.trace()
        }
    }

    Repeater {
        model: decks.length

        Item {
            LoadToDeckFilter {
                deckIndex: parseInt(root.decks[index])
            }

            DeckProtectFilter {
                deckIndex: parseInt(root.decks[index])
            }

            SyncFilter {
                deckIndex: parseInt(root.decks[index])
            }
        }
    }

    ActionTranslatorStateChangeNotifier {
        prop: Planck.getProperty("/GUI/CloseDialogs")
        onChanged: currentOverlay.hide()
        enabled: hasOverlay
    }

    Binding {
        target: Planck.getProperty("/GUI/HasOpenDialogs").translator
        property: "state"
        value: root.dialogOpen
        restoreMode: Binding.RestoreBinding
        when: planckQuickView.isMainScreen
    }

    function destroyForegroundChildren() {
        for (var i = 0; i < foreground.children.length; ++i) {
            foreground.children[i].destroy()
        }
    }

    function tearDown() {
        if (currentOverlay) {
            currentOverlay.hide()
        }

        destroyForegroundChildren()
    }

    // To keep dialogOpen free of direct FX popout bindings.
    readonly property var embeddedDJFx: PlanckGUI.views.embeddedDJFx
    property bool djFxSelectDialogOpen: false
    function updateDjFxSelectDialogOpen() {
        // Defer update to the next event turn to avoid binding loops.
        Qt.callLater(function () {
            root.djFxSelectDialogOpen = !!(
                root.embeddedDJFx?.fx1?.selectionPopoutVisible || root.embeddedDJFx?.fx2?.selectionPopoutVisible
            )
        })
    }
    Connections {
        target: embeddedDJFx?.fx1 ?? null
        function onSelectionPopoutVisibleChanged() {
            root.updateDjFxSelectDialogOpen()
        }
    }
    Connections {
        target: embeddedDJFx?.fx2 ?? null
        function onSelectionPopoutVisibleChanged() {
            root.updateDjFxSelectDialogOpen()
        }
    }

    readonly property bool dialogOpen: (uiLoader.item && uiLoader.item.dialogOpen) ||
        djFxSelectDialogOpen ||
        foregroundHasChildren
    onDialogOpenChanged: () => {
        PlanckGUI.views.dialogOpenChanged(dialogOpen)
    }

    property string updateFilePath

    property Component productLayoutComponent

    // currentOverlay are controlled by OverlayCore.qml
    property var currentOverlay // OverlayCore fails here with OverlayCore.qml:9: Error: Cannot assign QObject* to OverlayCore_QMLTYPE_27*
    readonly property bool hasOverlay: !!currentOverlay

    readonly property bool foregroundHasChildren: foreground.children.length > 0

    readonly property var waveformDisplayTypes: [WaveformOverviewView.Praline, WaveformOverviewView.Butterfly]
    property int waveformOverviewDisplayType: waveformDisplayTypes[
        Planck.getProperty("/Client/Preferences/Profile/Application/TrackOverviewStyle").translator.index
    ]

    property alias robotoLightFontLoader: robotoLightFontLoaderObj
    QtObject {
        id: robotoLightFontLoaderObj
        readonly property string name: Style.fontH5Light.family
    }

    property alias robotoRegularFontLoader: robotoRegularFontLoaderObj
    QtObject {
        id: robotoRegularFontLoaderObj
        readonly property string name: Style.fontH5.family
    }

    property alias robotoMediumFontLoader: robotoMediumFontLoaderObj
    QtObject {
        id: robotoMediumFontLoaderObj
        readonly property string name: Style.fontH5Medium.family
    }

    property alias robotoBoldFontLoader: robotoBoldFontLoaderObj
    FontLoader {
        id: robotoBoldFontLoaderObj
        source: "Fonts/Roboto-Bold.ttf"
    }

    readonly property bool isRadxa: Planck.isRadxa()
    property bool showShutdownImage: true

    property var keyColors: [
        Style.key08BColor,
        Style.key08AColor,
        Style.key09BColor,
        Style.key09AColor,
        Style.key10BColor,
        Style.key10AColor,
        Style.key11BColor,
        Style.key11AColor,
        Style.key12BColor,
        Style.key12AColor,
        Style.key01BColor,
        Style.key01AColor,
        Style.key02BColor,
        Style.key02AColor,
        Style.key03BColor,
        Style.key03AColor,
        Style.key04BColor,
        Style.key04AColor,
        Style.key05BColor,
        Style.key05AColor,
        Style.key06BColor,
        Style.key06AColor,
        Style.key07BColor,
        Style.key07AColor,
    ]

    function getColorForKey(key, defaultColor) {
        var keyIndex = Planck.getKeyIndex(key)
        if (keyIndex >= 0 && keyIndex < keyColors.length) {
            return keyColors[keyIndex]
        }
        return defaultColor
    }

    Item {
		id: uiContainer

		Rectangle {
			anchors.fill: parent
			z: 1000000
			visible: root.scLogin !== ""
			color: "#e0000000"
			readonly property var service: root.scServices.find(s => s.id === root.scLogin)
			MouseArea { anchors.fill: parent }
			Rectangle {
				anchors.centerIn: parent
				width: 1040; height: 660
				radius: 24
				color: Style.surface02Color
				Rectangle {
					x: 40; y: 60
					width: 540; height: 540
					radius: 16
					color: "white"
					readonly property bool renew: root.scLoginStatus === "expired" || root.scLoginStatus === "error"
					Image {
						anchors.centerIn: parent
						width: 508; height: 508
						smooth: false
						cache: false
						opacity: parent.renew ? 0.08 : 1
						visible: root.scLoginSerial > 0
						source: root.scLogin && root.scLoginSerial > 0 ? "http://127.0.0.1:8080/v1/enginex/login/qr?provider=" + root.scLogin + "&n=" + root.scLoginSerial : ""
					}
					Text {
						anchors.centerIn: parent
						width: 460
						visible: parent.renew
						horizontalAlignment: Text.AlignHCenter
						wrapMode: Text.WordWrap
						text: root.scT((Math.scI18n ? Math.scI18n.t("Коснитесь, чтобы создать новый QR-код") : "Коснитесь, чтобы создать новый QR-код"))
						color: "black"
						font: Style.fontH0
					}
					MouseArea {
						anchors.fill: parent
						enabled: parent.renew
						onClicked: root.scLoginBegin(root.scLogin)
					}
				}
				Image {
					x: 620; y: 70
					width: 88; height: 88
					mipmap: true
					source: root.scLogin ? root.scIcon(root.scLogin) : ""
				}
				Text {
					x: 620; y: 180
					width: 380
					text: parent.parent.service ? parent.parent.service.name : ""
					color: Style.font02Color
					font: Style.fontH0
				}
				Text {
					x: 620; y: 240
					width: 380
					wrapMode: Text.WordWrap
					color: Style.font02Color
					font: Style.fontH1
					text: {
						if (root.scLoginStatus === "error") return root.scT("Couldn't load the login code. Tap the code to retry.")
						if (root.scLoginStatus === "expired") return root.scT("The QR code expired.")
						if (root.scLoginStatus === "scanned") return root.scT("Confirm on your phone")
						if (root.scLogin === "netease") return root.scT("Scan in the NetEase Cloud Music app, not with the camera or WeChat") + "

" + root.scT("Only one phone? Take a photo of this code, then in the app tap Scan and pick the photo from Album.")
						return root.scT(root.scLoginLocal ? "Scan with your phone camera. Phone and deck must be on the same network." : "Scan with your phone camera.")
					}
				}
				Rectangle {
					x: 620; y: 520
					width: 380; height: 80
					radius: 16
					color: closeArea.pressed ? Style.focus02Color : Style.surface03Color
					Text {
						anchors.centerIn: parent
						text: root.scT((Math.scI18n ? Math.scI18n.t("Не сейчас") : "Не сейчас"))
						color: Style.font02Color
						font: Style.fontH1
					}
					MouseArea {
						id: closeArea
						anchors.fill: parent
						onClicked: { root.scLogin = ""; root.scLoginOpen = "" }
					}
				}
			}
		}

		// Like stock RetryingHint.qml: passive feedback. Modal prompts.post would
		// steal live playback controls and focus (#142).
		Rectangle {
			objectName: "EngineX_UsbPreparingBanner"
			enabled: false
			visible: root.scUsbPreparing || root.scUsbPrepareError !== ""
			z: 900
			anchors.horizontalCenter: parent.horizontalCenter
			y: 16
			height: 46
			width: Math.min(parent.width - 32, scUsbPreparingLabel.implicitWidth + 36)
			radius: 8
			color: Style.surface03Color
			border.width: 1
			border.color: root.scUsbPrepareError !== "" ? (Style.errorColor || "#e05050") : Style.active01Color
			Text {
				id: scUsbPreparingLabel
				anchors.centerIn: parent
				width: Math.min(implicitWidth, parent.width - 24)
				elide: Text.ElideRight
				text: root.scUsbLoadingText()
				color: Style.font02Color
				font.pixelSize: 22
				font.family: root.robotoMediumFontLoader.name
			}
		}
		width: planckQuickView.defaultScreenSize.width * 100 / (root.scUIScale || 100)
		height: planckQuickView.defaultScreenSize.height * 100 / (root.scUIScale || 100)
		scale: (root.scUIScale || 100) / 100
		anchors.centerIn: parent

        Rectangle {
            z: ZValues.SplashScreen
			parent: Overlay.overlay ? Overlay.overlay : uiContainer
			anchors.fill: parent
            color: Style.splashScreenBackgroundColor

            property url imgPath: Qt.resolvedUrl(`./img/Shutdown${PlanckGUI.views.isPortrait ? "_portrait" : ""}.png`)

            visible: root.isQuitting
            onVisibleChanged: {
                if (visible) {
                    switch (Planck.quitReason()) {
                        case QuitReasons.FeatureUnlocked:
                            image.source = `img/FeatureUnlocked${PlanckGUI.views.isPortrait ? "_portrait" : ""}.png`
                            break

                        case QuitReasons.Reboot:
                            image.source = Qt.resolvedUrl(
                                `img/Restarting${PlanckGUI.views.isPortrait ? "_portrait" : ""}.png`
                            )
                            break

                        case QuitReasons.ControllerMode:
                        case QuitReasons.TestApp:
                            image.source = Qt.resolvedUrl(
                                `img/Switching${PlanckGUI.views.isPortrait ? "_portrait" : ""}.png`
                            )
                            break

                        case QuitReasons.UpdateFromFile:
                            image.source = Qt.resolvedUrl(
                                `img/DiskUpdate${PlanckGUI.views.isPortrait ? "_portrait" : PlanckGUI.views.isAspect16x9 ? "_16x9" : ""}.png`
                            )
                            break

                        case QuitReasons.UpdateFromUrl:
                            image.source = Qt.resolvedUrl(
                                `img/WebUpdate${PlanckGUI.views.isPortrait ? "_portrait" : ""}.png`
                            )
                            break

                        default:
                            image.source = Qt.resolvedUrl(
                                `img/Shutdown${PlanckGUI.views.isPortrait ? "_portrait" : PlanckGUI.views.isAspect16x9 ? "_16x9" : ""}.png`
                            )
                            break
                    }

                    for (var i = 0; i < root.foreground.children.length; ++i) {
                        if (root.foreground.children[i].close) {
                            root.foreground.children[i].close()
                        }
                    }
                }
            }

            opacity: root.isQuitting ? 1.0 : 0.0
            Behavior on opacity {
                NumberAnimation {
                    duration: 100
                }
            }

            Image {
                id: image
                anchors.fill: parent
                visible: root.showShutdownImage
                source: Qt.resolvedUrl(`./img/Shutdown${PlanckGUI.views.isPortrait ? "_portrait" : ""}.png`)
            }
        }

        PowerLossIndicator {
            id: powerLossIndicator
            anchors.fill: uiContainer
            z: root.foreground.z + 1
        }

        HardwareCheck {}

        Loader {
            id: uiLoader

            anchors.fill: parent

            sourceComponent: Item {
                id: uiContent
                anchors.fill: parent

                readonly property bool dialogOpen: productLayoutLoader.item.dialogOpen

                Rectangle {
                    anchors.fill: parent
                    color: Style.base01Color

                    Loader {
                        id: productLayoutLoader
                        sourceComponent: root.productLayoutComponent
                        anchors.fill: parent
                    }

                    // RedRect { z: 10000 }
                    // GreenRect { z: 10000; x: 110 }
                    Retro {
                        anchors.fill: parent
                        sourceItem: productLayoutLoader.item
                    }
                }

                Loader {
                    id: frameTimerLoader
                    parent: Overlay.overlay ? Overlay.overlay : uiContent
                    z: ZValues.FrameTimer
                    anchors {
                        right: parent.right
                        rightMargin: 10
                        top: parent.top
                        topMargin: 5
                    }

                    sourceComponent: FrameTimer {}
                    active: Planck.isInternalBuild()
                }

                Loader {
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        top: parent.top
                        topMargin: 5
                    }
                    sourceComponent: FrameTimes {}
                    active: Planck.isInternalBuild() && Planck.isRadxa()
                }

                SplashScreen {
                    objectName: "SplashScreenLoader"
                    id: scBootSplash
                    Timer {
                        id: scBootReadyTimer
                        property bool sent: false
                        property var request: null
                        property double requestAt: 0
                        interval: 1000; repeat: true
                        running: !scBootSplash.active && planckQuickView.isMainScreen && !sent
                        onTriggered: {
                            if (request) {
                                if (Date.now() - requestAt > 5000) {
                                    const old = request; request = null; old.abort()
                                }
                                return
                            }
                            const x = new XMLHttpRequest()
                            request = x; requestAt = Date.now()
                            x.onreadystatechange = function() {
                                if (x.readyState !== XMLHttpRequest.DONE || request !== x) return
                                request = null
                                if (x.status !== 200 || scBootSplash.active) return
                                let token = ""
                                try { token = JSON.parse(x.responseText).token || "" } catch (e) { return }
                                if (!token) return
                                const ack = new XMLHttpRequest()
                                request = ack; requestAt = Date.now()
                                ack.onreadystatechange = function() {
                                    if (ack.readyState !== XMLHttpRequest.DONE || request !== ack) return
                                    request = null
                                    if (ack.status === 200 || ack.status === 204) sent = true
                                }
                                ack.open("POST", "http://127.0.0.1:8080/v1/enginex/boot/ready", true)
                                ack.setRequestHeader("Content-Type", "application/json")
                                ack.send(JSON.stringify({token: token}))
                            }
                            x.open("GET", "http://127.0.0.1:8080/v1/enginex/boot", true)
                            x.send()
                        }
                    }

                    z: ZValues.SplashScreen
                    parent: Overlay.overlay ? Overlay.overlay : uiContent
                    source: productLayoutLoader.item.splashScreenImageLocation
                    onActiveChanged: PlanckGUI.views.newFeaturePopupNotifier &&
                        PlanckGUI.views.newFeaturePopupNotifier.handleSplashScreenActiveChange(active)
                }
            }
        }

        Loader {
            anchors.fill: parent
            z: ZValues.Keyboard
            parent: Overlay.overlay ? Overlay.overlay : uiContainer
            active: isRadxa && planckQuickView.isMainScreen
            source: Qt.resolvedUrl("./Items/Keyboard.qml")
        }

        SystemMonitor {
            id: systemMonitor
            z: ZValues.SystemMonitor
            anchors {
                right: parent.right
                bottom: parent.bottom
                margins: 5
            }
        }

        PageCacheInfo {
            anchors {
                right: parent.right
                bottom: parent.bottom
                margins: 5
            }
        }

        Loader {
            sourceComponent: Screensaver {
                view: PlanckGUI.views.screensaverView
            }
            active: Config.ui.hasScreenSaver
        }

        Loader {
            anchors.fill: parent

            sourceComponent: PhotoAlbumScreen {
                anchors.fill: parent
                control: PlanckGUI.views.photoAlbumView
            }

            active: Planck.isInternalBuild()
            visible: active
        }

        SystemTestInfo {
            id: systemTestInfo
            z: ZValues.SystemTestInfo
            anchors.fill: parent
            infoFont: testFont.font
            subInfoFont: testFont.font
            property AIRFont testFont: AIRFont {
                pointSizeF: 70
                family: root.robotoRegularFontLoader.name
            }
        }

        Loader {
            id: atDebugPanel
            z: ZValues.SystemTestInfo
            y: -1
            anchors.horizontalCenter: parent.horizontalCenter
            width: 300
            height: 20

            active: Planck.isQmlAutoTestingEnabled()

            sourceComponent: ATDebugPanel {}
        }

        QmlWarnings {
            id: qmlWarnings
            z: ZValues.QMLWarnings
            enabled: false
        }
    }

    // Note: Most of these shortcuts are filtered out for non-INTERNAL builds
    // If you want to enable a shortcut for all build types, you need to add them
    // into the existing list in EmbeddedShortcutFilter.cpp

    Action {
        readonly property QObjProperty pIndex: Planck.getRedirectProperty("/Qml/ControlFocus/Index")
        shortcut: "Z"
        enabled: pIndex && pIndex.translator
        onTriggered: pIndex.translator.incValue(0, 1, 0, false)
    }
    Action {
        readonly property QObjProperty pIndex: Planck.getRedirectProperty("/Qml/ControlFocus/Index")
        shortcut: "T"
        enabled: pIndex && pIndex.translator
        onTriggered: pIndex.translator.decValue(0, 0, 1, false)
    }
    Action {
        readonly property QObjProperty pAction: Planck.getRedirectProperty("/Qml/ControlFocus/Action")
        shortcut: "U"
        enabled: pAction && pAction.translator
        onTriggered: pAction.translator.state = true
    }
    Action {
        readonly property QObjProperty pBack: Planck.getRedirectProperty("/Qml/ControlFocus/Back")
        shortcut: "B"
        enabled: pBack && pBack.translator
        onTriggered: pBack.translator.state = true
    }
    Action {
        readonly property QObjProperty pForward: Planck.getRedirectProperty("/Qml/ControlFocus/Forward")
        shortcut: "F"
        enabled: pForward && pForward.translator
        onTriggered: pForward.translator.state = true
    }
    Action {
        shortcut: "Tab"
        onTriggered: Planck.getProperty("/Qml/ControlFocus/FocusArea").translator.incValue(0, 1, 0, true)
    }

    Action {
        shortcut: "Shift+Tab"
        onTriggered: Planck.getProperty("/Qml/ControlFocus/FocusArea").translator.decValue(0, 0, 1, true)
    }

    Action {
        shortcut: "V"
        onTriggered: Planck.getProperty("/Engine/ShiftViewBehaviour/SinglePress").translator.trigger()
    }

    Action {
        shortcut: "Shift+V"
        onTriggered: root.scViewCycleProperty.translator.trigger()
    }

    Action {
        shortcut: "P"
        onTriggered: Planck.getProperty("/Client/Librarian/AddToPrepareArea").translator.state = true
    }

    Action {
        shortcut: "Shift+L"
        onTriggered: Planck.getProperty("/Engine/Deck%1/Track/AutoLoopEnable".arg(activeDecks[0])).translator.state =
            true
    }

    Action {
        shortcut: "Shift+N"
        onTriggered: Planck.getProperty("/Engine/Deck%1/Track/NextTrack".arg(activeDecks[0])).translator.state = true
    }

    Action {
        shortcut: "Shift+P"
        onTriggered: Planck.getProperty("/Engine/Deck%1/Track/PreviousTrack".arg(activeDecks[0])).translator.state =
            true
    }

    Action {
        shortcut: "Alt+Y"
        onTriggered: Planck.getProperty(
            `/Spoof/Temperature/thermal_zone${activeDecks[0]}/Increase`
        ).translator.trigger()
        enabled: Planck.hasCommandLineArgument("spoofSensors")
    }

    Action {
        shortcut: "Alt+X"
        onTriggered: Planck.getProperty(
            `/Spoof/Temperature/thermal_zone${activeDecks[0]}/Decrease`
        ).translator.trigger()
        enabled: Planck.hasCommandLineArgument("spoofSensors")
    }

    Action {
        shortcut: "ALT+P"
        readonly property QObjProperty pPadsView: Planck.getProperty("/Engine/Deck1/Pads/View")
        readonly property QObjProperty pPadIndexOffset: Planck.getProperty("/Engine/Deck1/Pads/IndexOffset")

        onTriggered: {
            pPadsView.translator.incValue(0, 1, 0, true)
            const defaultBankPadOffset =
                pPadsView.translator.string === "AUTO" ? Config.audio.deck.defaultAutoLoopBankPadOffset : 0

            if (pPadIndexOffset.translator.unnormalized !== defaultBankPadOffset) {
                pPadIndexOffset.translator.unnormalized = defaultBankPadOffset
            }
        }
    }

    Action {
        shortcut: "ALT+I"
        readonly property QObjProperty pPadIndexOffset: Planck.getProperty("/Engine/Deck1/Pads/IndexOffset")
        readonly property int padIndexOffset: pPadIndexOffset.translator.unnormalized
        readonly property int maxPadIndexOffset: pPadIndexOffset.translator.maximum

        onTriggered: pPadIndexOffset.translator.unnormalized = padIndexOffset ? 0 : maxPadIndexOffset
    }

    Action {
        readonly property QObjProperty pJumpForward: Planck.getProperty(
            "/Engine/Deck%1/Track/BeatJump/JumpForward".arg(activeDecks[0])
        )
        shortcut: "Alt+F"
        enabled: pJumpForward && pJumpForward.translator
        onTriggered: pJumpForward.translator.state = true
    }

    Action {
        readonly property QObjProperty pStartTest: Planck.getProperty("/QmlTesting/StartSystemTest")
        readonly property QObjProperty pFinishTest: Planck.getProperty("/QmlTesting/FinishSystemTest")
        readonly property QObjProperty pTestResults: Planck.getProperty("/QmlTesting/SystemTestResults")
        shortcut: "Alt+T"
        enabled: pStartTest &&
            pStartTest.translator &&
            pFinishTest &&
            pFinishTest.translator &&
            pTestResults &&
            pTestResults.translator
        onTriggered: {
            if (pFinishTest.translator.state) {
                pStartTest.translator.state = false
                pFinishTest.translator.state = false
                pTestResults.translator.entries = []
            }
            pStartTest.translator.state = true
        }
    }

    Action {
        shortcut: "ALT+E"
        readonly property QObjProperty pTouchFxViewEnabled: Planck.getProperty("/GUI/TouchFxViewEnabled")
        onTriggered: {
            pTouchFxViewEnabled.translator.state = true
        }
    }

    Action {
        readonly property QObjProperty pSongEditMode: Planck.getProperty("/Client/Librarian/SongEditMode")
        readonly property QObjProperty pCloseDialogs: Planck.getProperty("/GUI/CloseDialogs")
        readonly property QObjProperty pShowBrowseView: Planck.getProperty("/GUI/ShowBrowseView")
        readonly property QObjProperty pCollections: Planck.getProperty("/Client/Librarian/Collections")
        readonly property QObjProperty pCollectionCategories: Planck.getProperty(
            "/Client/Librarian/CollectionCategories"
        )
        readonly property QObjProperty pFocusArea: Planck.getProperty("/Qml/ControlFocus/FocusArea")
        readonly property QObjProperty pSearch: Planck.getProperty("/Client/Librarian/Search")
        readonly property QObjProperty pSearchCollection: Planck.getProperty("/Client/Librarian/SearchCollection")

        shortcut: StandardKey.Find
        enabled: !root.foregroundHasChildren && !Qt.inputMethod.visible
        onTriggered: {
            pSongEditMode.translator.state = false
            pCloseDialogs.translator.state = true
            pShowBrowseView.translator.state = true
            if (pCollections.translator.string !== CollectionNameSearch &&
                pCollections.translator.string !== CollectionNameStreamingSearch) {
                pSearchCollection.translator.string = pCollections.translator.string
            }
            if (pCollectionCategories.translator.string === CollectionCategoryStreaming) {
                pCollections.translator.string = CollectionNameStreamingSearch
            } else {
                pCollections.translator.string = CollectionNameSearch
            }
            pFocusArea.translator.string = FocusAreaSearchField
            pSearch.translator.state = true
        }
    }

    Action {
        shortcut: "CTRL+O"
        onTriggered: {
            if (waveformOverviewDisplayType === WaveformOverviewView.Butterfly) {
                waveformOverviewDisplayType = WaveformOverviewView.Praline
            } else {
                waveformOverviewDisplayType = WaveformOverviewView.Butterfly
            }
        }
    }

    Action {
        enabled: root.useFakeAC
        shortcut: "CTRL++"
        onTriggered: {
            root.fakeAC.batteryPower = Math.min(1.0, root.fakeAC.batteryPower + 0.05)
        }
    }

    Action {
        enabled: root.useFakeAC
        shortcut: "CTRL+-"
        onTriggered: {
            root.fakeAC.batteryPower = Math.min(1.0, root.fakeAC.batteryPower - 0.05)
        }
    }

    Action {
        shortcut: "CTRL+,"
        onTriggered: PlanckGUI.views.controlCenter.open()
    }

    Action {
        shortcut: "CTRL+1"
        onTriggered: PlanckGUI.views.controlCenter.openTab(ControlCenterTabNameControlCenter)
    }

    Action {
        shortcut: "CTRL+2"
        onTriggered: PlanckGUI.views.controlCenter.openTab(ControlCenterTabNameUserProfile)
    }

    Action {
        shortcut: "CTRL+3"
        onTriggered: PlanckGUI.views.controlCenter.openTab(ControlCenterTabNameSettings)
    }

    Action {
        shortcut: "ALT+,"
        onTriggered: Planck.getProperty("/GUI/SelectDatabaseSource").translator.state =
            !Planck.getProperty("/GUI/SelectDatabaseSource").translator.state
    }

    Action {
        shortcut: "W"
        onTriggered: Planck.getProperty("/GUI/ShowWifiView").translator.state =
            !Planck.getProperty("/GUI/ShowWifiView").translator.state
    }

    Action {
        shortcut: "O"
        onTriggered: Planck.librarianController.wifiController.infoDialogVisible =
            !Planck.librarianController.wifiController.infoDialogVisible
    }

    Action {
        shortcut: "F1"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/RecallA").translator.trigger()
    }

    Action {
        shortcut: "F2"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/RecallB").translator.trigger()
    }

    Action {
        shortcut: "F3"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/RecallC").translator.trigger()
    }

    Action {
        shortcut: "Alt+F1"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/StoreA").translator.trigger()
    }

    Action {
        shortcut: "Alt+F2"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/StoreB").translator.trigger()
    }

    Action {
        shortcut: "Alt+F3"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/StoreC").translator.trigger()
    }

    Action {
        shortcut: isRadxa ? "Shift+F13" : "Shift+F1"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/RemoveA").translator.trigger()
    }

    Action {
        shortcut: isRadxa ? "Shift+F14" : "Shift+F2"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/RemoveB").translator.trigger()
    }

    Action {
        shortcut: isRadxa ? "Shift+F15" : "Shift+F3"
        enabled: Planck.playlistBankKeyboardFeature && Planck.librarianController.playlistBankController
        onTriggered: Planck.getProperty("/Client/Librarian/PlaylistBank/RemoveC").translator.trigger()
    }

    readonly property bool overlayReady: !!Overlay.overlay
    onOverlayReadyChanged: {
        if (!overlayReady) {
            return
        }

        //The Control Center's parentage needs to be reversed for virtual console; not sure why.
        if (isVirtualConsole) {
            Overlay.overlay.parent = uiContainer.parent
        } else {
            uiContainer.parent = Overlay.overlay.parent
            systemMonitor.parent = Overlay.overlay
            systemTestInfo.parent = Overlay.overlay
            atDebugPanel.parent = Overlay.overlay
            qmlWarnings.parent = Overlay.overlay
            powerLossIndicator.parent = Overlay.overlay
        }

        Overlay.overlay.parent.rotation = planckQuickView.screenRotation
		Overlay.overlay.anchors.fill = uiContainer
		Overlay.overlay.scale = Qt.binding(function() { return uiContainer.scale })
    }
    Component.onCompleted: {
        if (!isVirtualConsole) {
            planckQuickView.setFixedSize(
                Qt.size(planckQuickView.defaultScreenSize.width, planckQuickView.defaultScreenSize.height - 1)
            )
        }
    }
}
