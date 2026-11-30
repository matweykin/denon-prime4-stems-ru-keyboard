import QtQuick 2.15
import QtQuick.Layouts 1.15

import Planck 1.0
import "../../Items/Base"

OverlayHeader {
    objectName: "MatchRuleMenuHeader"
    title: (Math.scI18n ? Math.scI18n.t("Правила Match") : "Правила Match")
    titleComponentAttachment: null
}
