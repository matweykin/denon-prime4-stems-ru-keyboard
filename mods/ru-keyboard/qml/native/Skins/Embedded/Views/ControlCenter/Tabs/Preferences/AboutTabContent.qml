import QtQuick 2.12
import QtQuick.Layouts 1.12
import "Entries"
import "Entries/Base"
import "Base"

FlickableTabContent {
    visible: true
    width: PrefsComponentSizes.Widths.Default
    content: [
        ProductName {},
        Update {},
        UpdateFirmware {},
        MidiDevices {},
        OtherUpdates {},
        Item {
            width: 1
            height: 16
        },
        Analytics {},
        Legal {},
        GatherDebugInformation {},
        FactoryReset {},

		ColumnLayout {
			id: scAboutConsoleQr
			objectName: "EngineX_AboutConsoleQR"
			Layout.fillWidth: true
			Layout.topMargin: 8
			Layout.bottomMargin: 8
			spacing: 8
			visible: !!root.scConsoleUrl
			Text {
				Layout.alignment: Qt.AlignHCenter
				color: "#ffffff"
				font.pixelSize: 18
				font.bold: true
				text: (Math.scI18n ? Math.scI18n.t("Отсканируйте QR-код, чтобы открыть панель") : "Отсканируйте QR-код, чтобы открыть панель")
			}
			Rectangle {
				Layout.alignment: Qt.AlignHCenter
				width: 196
				height: 196
				radius: 10
				color: "#ffffff"
				Image {
					id: scAboutQrImage
					objectName: "EngineX_AboutConsoleQRImage"
					anchors.centerIn: parent
					width: 180
					height: 180
					smooth: false
					cache: false
					fillMode: Image.PreserveAspectFit
					source: scAboutConsoleQr.visible ? ("http://127.0.0.1:8080/v1/enginex/console-qr?url=" + encodeURIComponent(root.scConsoleUrl)) : ""
				}
			}
			Text {
				objectName: "EngineX_AboutConsoleQRUrl"
				Layout.alignment: Qt.AlignHCenter
				Layout.fillWidth: true
				leftPadding: 24; rightPadding: 24
				horizontalAlignment: Text.AlignHCenter
				wrapMode: Text.WrapAnywhere
				color: "#9a9a9a"
				font.pixelSize: 15
				text: root.scConsoleUrl
				textFormat: Text.PlainText
			}
		}
    ]
}
