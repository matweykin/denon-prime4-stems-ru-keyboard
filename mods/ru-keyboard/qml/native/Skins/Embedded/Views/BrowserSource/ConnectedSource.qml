import QtQuick
import Planck
import EngineOS.UI.Style

ListView {
    id: connectedSource
    objectName: "ConnectedSource"

    readonly property bool expanded: PlanckGUI.views.sourceScreenView.expanded

    readonly property int separatorWidth: width - (expanded ? 64 : 32)
    readonly property int seperatorHeight: 2

    readonly property int delegateLeftPadding: expanded ? 24 : 8
    readonly property int delegateRightPadding: expanded ? 24 : 8
    readonly property int delegateHorizontalSpacing: expanded ? 16 : 8

    implicitWidth: 300
    implicitHeight: 300
    spacing: 2
    model: Planck.librarianController.browserSourceControllerPtr().connectedSourceModel()
	currentIndex: -1

	property var scTidalRow: null
	property string scFocusKind: ""
	property int scFocusRow: -1
	property string scFocusService: ""
	readonly property var pScSourceIndex: Planck.getProperty("/Qml/ControlFocus/ScSourceIndex")
	readonly property var pScSourceSelect: Planck.getProperty("/Qml/ControlFocus/ScSourceSelect")
	function scHiddenSourceName(name, typeText) {
		return typeText === "Streaming" && ["TIDAL", "Tidal", "SoundCloud", "Beatport", "Beatport LINK", "Apple Music"].indexOf(String(name || "")) >= 0
	}
	// EngineX's internal save drive (engine-ui-guard registers it with -extraDriveDir):
	// Engine keeps streamed tracks' cues, loops and grids there and has nothing on it
	// to browse, so it is never listed. Known by its path, a user's drive can have any
	// name; Engine Link offers the other deck's as net://<that deck>/stream-save.
	function scHiddenSource(id, name, typeText) {
		const path = String(id || "")
		return path === "/data/enginex/stream-save" || (path.startsWith("net://") && path.endsWith("/stream-save")) || scHiddenSourceName(name, typeText)
	}
	function scFindAvailableSource() {
		let p = connectedSource.parent
		while (p && p.objectName !== "SourceScreenContentColumn" && p.parent) p = p.parent
		if (!p) return null
		function walk(n) {
			if (!n) return null
			if (n.objectName === "AvailableSource") return n
			const ch = n.children || []
			for (let i = 0; i < ch.length; i++) {
				const hit = walk(ch[i])
				if (hit) return hit
			}
			return null
		}
		return walk(p)
	}
	function scEnsureVisible(item) {
		if (!item) return
		let p = connectedSource.parent
		while (p && typeof p.ensureItemVisible !== "function") p = p.parent
		if (p) p.ensureItemVisible(item)
	}
	function scEntries() {
		const list = []
		const sources = Planck.librarianController.browserSourceControllerPtr()
		const cm = sources.connectedSourceModel()
		for (let i = 0; cm && i < cm.rowCount(); i++) {
			const nm = cm.data(cm.index(i, 0), root.scSourceNameRole)
			if (!scHiddenSource(nm, nm, root.scSourceTypeText(cm, i))) list.push({ kind: "conn", row: i, id: "" })
		}
		const svcs = root.scServices.filter(s => root.scSources.indexOf(s.id) >= 0)
		for (let i = 0; i < svcs.length; i++) {
			list.push({ kind: "footer", row: i, id: svcs[i].id })
		}
		if (connectedSource.expanded) {
			const am = sources.availableSourceModel()
			for (let i = 0; am && i < am.rowCount(); i++) {
				const nm = am.data(am.index(i, 0), root.scSourceNameRole)
				if (!scHiddenSource(nm, nm, root.scSourceTypeText(am, i))) list.push({ kind: "avail", row: i, id: "" })
			}
		}
		return list
	}
	function scSyncAvailFocus() {
		const avail = scFindAvailableSource()
		if (avail) avail.scFocusRow = scFocusKind === "avail" ? scFocusRow : -1
	}
	function scStep(dir) {
		const list = scEntries()
		if (!list.length) return
		let cur = -1
		for (let i = 0; i < list.length; i++) {
			if (list[i].kind === scFocusKind && (scFocusKind === "footer" ? list[i].id === scFocusService : list[i].row === scFocusRow)) {
				cur = i
				break
			}
		}
		const next = cur < 0 ? (dir < 0 ? list.length - 1 : 0) : Math.max(0, Math.min(list.length - 1, cur + (dir < 0 ? -1 : 1)))
		const e = list[next]
		scFocusKind = e.kind
		scFocusRow = e.row
		scFocusService = e.id
		scSyncAvailFocus()
		if (e.kind === "conn") scEnsureVisible(connectedSource.itemAtIndex ? connectedSource.itemAtIndex(e.row) : null)
		else if (e.kind === "footer") scEnsureVisible(connectedSource.footerItem ? connectedSource.footerItem.scRepeater.itemAt(e.row) : null)
	}
	function scActivate() {
		if (!scFocusKind) { scStep(1); return }
		const sources = Planck.librarianController.browserSourceControllerPtr()
		if (scFocusKind === "footer" && scFocusService) {
			root.scOpen(scFocusService)
			return
		}
		if (scFocusKind === "conn" && scFocusRow >= 0) {
			const cm = sources.connectedSourceModel()
			if (cm && scFocusRow < cm.rowCount()) sources.select(cm.index(scFocusRow, 0))
			return
		}
		if (scFocusKind === "avail" && scFocusRow >= 0) {
			const am = sources.availableSourceModel()
			if (am && scFocusRow < am.rowCount()) sources.select(am.index(scFocusRow, 0))
			return
		}
	}
	Connections {
		target: PlanckGUI.views.sourceScreenView
		function onVisibleChanged() {
			if (!PlanckGUI.views.sourceScreenView.visible) {
				connectedSource.scFocusKind = ""
				connectedSource.scFocusRow = -1
				connectedSource.scFocusService = ""
				connectedSource.scSyncAvailFocus()
			} else if (connectedSource.scTidalRow && connectedSource.scTidalRow.isCurrent && root.scScope && root.scSources.indexOf(root.scScope) >= 0) {
				connectedSource.scFocusKind = "footer"
				connectedSource.scFocusService = root.scScope
				connectedSource.scFocusRow = -1
				connectedSource.scSyncAvailFocus()
			}
		}
	}
	Keys.onUpPressed: scStep(-1)
	Keys.onDownPressed: scStep(1)
	Keys.onReturnPressed: scActivate()
	Keys.onEnterPressed: scActivate()
	Connections {
		target: connectedSource.pScSourceIndex ? connectedSource.pScSourceIndex.translator : null
		function onStateChanged() {
			if (!PlanckGUI.views.sourceScreenView.visible || root.messageBoxOpen) return
			const v = connectedSource.pScSourceIndex.translator.value
			if (v !== 0) connectedSource.scStep(v < 0 ? -1 : 1)
		}
	}
	Connections {
		property int prevCount: 0
		Component.onCompleted: {
			const tr = connectedSource.pScSourceSelect && connectedSource.pScSourceSelect.translator
			if (tr) prevCount = tr.stateTrueCount
		}
		target: connectedSource.pScSourceSelect ? connectedSource.pScSourceSelect.translator : null
		function onStateChanged() {
			const tr = connectedSource.pScSourceSelect.translator
			if (!tr || !tr.state) return
			const c = tr.stateTrueCount
			if (prevCount !== c) {
				prevCount = c
				tr.state = false
				if (PlanckGUI.views.sourceScreenView.visible && !root.messageBoxOpen) connectedSource.scActivate()
			}
		}
	}
	footer: Column {
		// The repeater lives in the footer component: ListView-level code reaches it through this alias.
		property alias scRepeater: scFooterRepeater
		width: connectedSource.width
		Rectangle {
			objectName: "EngineX_UsbPreparingRow"
			visible: root.scUsbPreparing
			width: connectedSource.width
			height: root.scUsbPreparing ? 108 : 0
			enabled: false
			radius: 16
			color: Style.surface02Color
			Text {
				x: connectedSource.delegateLeftPadding + 80
				width: parent.width - (connectedSource.delegateLeftPadding + 96)
				anchors.verticalCenter: parent.verticalCenter
				elide: Text.ElideRight
				text: root.scUsbLoadingText()
				color: Style.font02Color
				font: Style.fontH1
			}
		}
		Repeater {
			id: scFooterRepeater
			model: root.scServices.filter(s => root.scSources.indexOf(s.id) >= 0)
			MouseArea {
				width: connectedSource.width
				height: 108
				onClicked: root.scOpen(modelData.id)
				Rectangle {
					anchors.fill: parent
					radius: 16
					color: (connectedSource.scFocusKind === "footer" && connectedSource.scFocusService === modelData.id) || parent.pressed ? Style.focus02Color : Style.surface02Color
					border.color: Style.icon02Color
					border.width: connectedSource.scTidalRow && connectedSource.scTidalRow.isCurrent && root.scScope === modelData.id ? 2 : 0
				}
				Image {
					x: connectedSource.delegateLeftPadding + 8
					anchors.verticalCenter: parent.verticalCenter
					width: 48; height: 48
					mipmap: true
					source: root.scIcon(modelData.id)
				}
				Text {
					x: connectedSource.delegateLeftPadding + 80
					anchors.verticalCenter: parent.verticalCenter
					text: modelData.name
					color: Style.font02Color
					font: Style.fontH1
				}
				MouseArea {
					anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
					width: 140
					visible: modelData.id !== "tidal" && modelData.id !== "rekordbox"
					onClicked: { root.scLoginOpen = ""; root.scLoginBegin(modelData.id) }
					Text {
						anchors.centerIn: parent
						text: root.scT(root.scLoggedIn.indexOf(modelData.id) >= 0 ? (Math.scI18n ? Math.scI18n.t("Сменить аккаунт") : "Сменить аккаунт") : (Math.scI18n ? Math.scI18n.t("Отсканируйте QR-код, чтобы войти") : "Отсканируйте QR-код, чтобы войти"))
						color: Style.font02Color
						font: Style.fontH3
					}
				}
			}
		}
	}
    delegate: ConnectedSourceDelegate {
        width: connectedSource.width
		height: connectedSource.scHiddenSource(connectedSource.model.data(modelIndex, root.scSourceNameRole), model.name, model.typeText) ? 0 : 108
		visible: !connectedSource.scHiddenSource(connectedSource.model.data(modelIndex, root.scSourceNameRole), model.name, model.typeText)
		Component.onCompleted: if (model.typeText === "Streaming" && (model.name === "TIDAL" || model.name === "Tidal")) connectedSource.scTidalRow = this
		Component.onDestruction: if (connectedSource.scTidalRow === this) connectedSource.scTidalRow = null
		leftPadding: connectedSource.delegateLeftPadding
        rightPadding: connectedSource.delegateRightPadding
        horizontalSpacing: connectedSource.delegateHorizontalSpacing
    }
	section.property: ""
    section.criteria: ViewSection.FullString
    section.delegate: Item {
        readonly property bool isFirstSection: section === connectedSource.currentSection

        anchors.horizontalCenter: parent.horizontalCenter
        width: connectedSource.separatorWidth
        height: isFirstSection ? 0 : connectedSource.spacing + connectedSource.seperatorHeight

        Rectangle {
            width: parent.width
            height: Math.min(parent.height, connectedSource.seperatorHeight)
            color: Style.surface03Color
        }
    }
}
