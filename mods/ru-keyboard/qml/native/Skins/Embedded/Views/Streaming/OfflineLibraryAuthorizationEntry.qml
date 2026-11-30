import QtQuick
import Planck 1.0
import UIKit.Style 1.0
import UIKit.Elements 1.0 as Elements
import UIKit.Elements.Settings 1.0 as ElementsSettings

ElementsSettings.Entry {
    id: authorizeForOfflineEntry
    objectName: "AuthorizeForOfflineEntry"
    label: (Math.scI18n ? Math.scI18n.t("Разрешено для офлайн-воспроизведения") : "Разрешено для офлайн-воспроизведения")

    property StreamingProviderInterface provider: null
    readonly property bool authorized: provider && provider.authorizedForOffline

    Text {
        visible: authorizeForOfflineEntry.authorized
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        color: Style.active02Color
        font: Style.mainFont(22)
        text: (Math.scI18n ? Math.scI18n.t("Разрешено") : "Разрешено")
    }

    Elements.SecondaryButton {
        visible: !authorizeForOfflineEntry.authorized
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        objectName: "AuthorizeButton"
        implicitHeight: 64
        implicitWidth: implicitContentWidth + leftPadding + rightPadding
        leftPadding: 32
        rightPadding: 32
        surfaceColor: Style.surface03Color
        labelText: (Math.scI18n ? Math.scI18n.t("Разрешить") : "Разрешить")
        labelFont: Style.mainFont(22)
        onClicked: authorizeForOfflineEntry.provider.authorizeForOffline()
    }
}
