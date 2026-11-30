import QtQuick 2.12
import QtQuick.Layouts 1.15
import "../../Entries/Base"

PrefsConditionalEntry {
    active: Planck.isRadxa()
    sourceComponent: PrefsValueEntry {
        text: (Math.scI18n ? Math.scI18n.t("Сеть") : "Сеть")
        value: "Touch to update ( may lead to dropouts! )"
        Layout.preferredHeight: value == "Touch to update ( may lead to dropouts! )"
            ? PrefsComponentSizes.Heights.Default
            : valueHeight

        MouseArea {
            anchors.fill: parent
            onClicked: {
                let lines = Planck.networkInformation()
                let curIf = ""
                let output = ""

                for (let line in lines) {
                    let l = lines[line]
                    if (l.length > 0 && l[0] !== " ") {
                        curIf = l.substr(0, l.indexOf(" "))
                        output += "<b>" + curIf + "</b>"
                        let hwAddrIdx = l.indexOf("HWaddr")
                        if (hwAddrIdx > 0) {
                            let hwAddr = l.substr(hwAddrIdx + 7)
                            output += " => MAC: " + hwAddr
                        }
                        output += "<br>"
                    }
                    if (l.indexOf("inet addr:") > 0) {
                        let ipIdx = l.indexOf("inet addr:")
                        let ipEndIdx = l.indexOf(" ", ipIdx + 10)
                        let BcastIdx = l.indexOf("Bcast:")
                        let BcastEndIdx = l.indexOf(" ", BcastIdx + 1)
                        let MaskIdx = l.indexOf("Mask:")
                        output += "ipV4: <b>" + l.substr(ipIdx + 10, ipEndIdx - ipIdx - 10) + "</b>"
                        if (BcastIdx > 0) {
                            output += "//" + l.substr(BcastIdx + 6, BcastEndIdx - BcastIdx - 6)
                        }
                        output += "//" + l.substr(MaskIdx + 5)
                        output += "<br>"
                    }
                    if (l.indexOf("inet6 addr:") > 0) {
                        output += "ipV6: " + l.substr(l.indexOf("inet6 addr:") + 12)
                        output += "<br>"
                    }
                }

                parent.value = output
            }
        }
    }
}
