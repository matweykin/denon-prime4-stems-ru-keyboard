import QtQuick 2.12
import QtQuick.Layouts 1.12
import Planck 1.0
import StateMap 1.0
import "../../Items/"

OverlayWithHeader {
    id: timeZoneSelectDialog
    objectName: "TimeZoneSelectDialog"
    pShow: Planck.getProperty("/GUI/ShowTimeZoneView")
    headline: (Math.scI18n ? Math.scI18n.t("Часовой пояс") : "Часовой пояс")
    info: (Math.scI18n ? Math.scI18n.t("Выберите часовой пояс") : "Выберите часовой пояс")

    // The previous implemention would call the preference view on boot
    // by accident. This fix will suffice for now. It does not preserve
    // the view state of the user, but only swaps between the time zone
    // and the preference view.
    // TODO: Proper implementation of time zone feature.

    onShownChanged: {
        if (!shown) {
            Qt.callLater(openSettingsTab)
        }
    }

    function openSettingsTab() {
        PlanckGUI.views.controlCenter.openTab(ControlCenterTabNameSettings)
    }

    contentComponent: RowLayout {
        id: timeZone

        property var selectedRegion

        Connections {
            target: timeZoneSelectDialog
            function onShownChanged() {
                if (timeZoneSelectDialog.shown) {
                    regionList.forceActiveFocus()

                    const currentRegion = Planck.timeDateController.getSystemTimeZoneRegion()
                    const index = regionList.model.findIndex(region => region.name === currentRegion)
                    setSelectionIndex(index)

                    if (index > 0) {
                        selectRegion()
                        regionList.positionViewAtIndex(index, ListView.Center)
                    }
                } else {
                    selectedRegion = null
                }
            }
        }

        spacing: 20

        Keys.onUpPressed: setSelectionIndex(pSelectionIndex.translator.unnormalized - 1)
        Keys.onDownPressed: setSelectionIndex(pSelectionIndex.translator.unnormalized + 1)
        Keys.onEnterPressed: select()
        Keys.onReturnPressed: select()

        function setSelectionIndex(index) {
            if (pSelectionIndex.translator) {
                pSelectionIndex.translator.unnormalized = index
            }
        }

        property QObjProperty pSelectionIndex: Planck.getProperty("/Client/TimeDate/TimeZone/SelectionIndex")

        readonly property int selectionIndex: pSelectionIndex && pSelectionIndex.translator
            ? pSelectionIndex.translator.unnormalized
            : -1
        onSelectionIndexChanged: {
            if (cityList.focus) {
                cityList.currentIndex = selectionIndex
            } else if (regionList.focus) {
                regionList.currentIndex = selectionIndex
            }
        }

        function selectRegion() {
            cityList.forceActiveFocus()
            selectedRegion = regionList.model[regionList.currentIndex]
        }

        function selectCity() {
            Planck.timeDateController.setSystemTimeZone(cityList.model[cityList.currentIndex].id)
            timeZoneSelectDialog.hide()
        }

        function select() {
            if (regionList.focus && regionList.currentIndex >= -1) {
                selectRegion()
            } else if (cityList.focus && cityList.currentIndex >= -1) {
                selectCity()
            }
        }

        Connections {
            target: Planck.timeDateController

            function onTimeZoneSelect() {
                select()
            }

            function onTimeZoneBack() {
                if (cityList.focus) {
                    selectedRegion = null
                    regionList.forceActiveFocus()
                    setSelectionIndex(regionList.currentIndex)
                } else {
                    timeZoneSelectDialog.hide()
                }
            }

            function onTimeZoneForward() {
                if (regionList.focus && regionList.currentIndex >= -1) {
                    selectRegion()
                }
            }
        }

        TimeZoneList {
            id: regionList
            objectName: "RegionList"

            Layout.preferredWidth: parent.width / 2
            Layout.fillHeight: true

            model: Planck.timeDateController.getTimeZoneRegions()

            onFocusChanged: {
                if (focus) {
                    timeZone.setSelectionIndex(regionList.currentIndex)
                    timeZone.pSelectionIndex.translator.maximum = model.length - 1
                }
            }

            delegate: TimeZoneListEntry {
                text: modelData.name

                selected: timeZone.selectedRegion ? timeZone.selectedRegion.name === modelData.name : false
                highlighted: ListView.isCurrentItem

                onPressed: forceActiveFocus()
                onClicked: {
                    timeZone.setSelectionIndex(index)
                    timeZone.selectRegion()
                }
            }
        }

        TimeZoneList {
            id: cityList
            objectName: "CityList"

            Layout.fillWidth: true
            Layout.fillHeight: true

            model: selectedRegion ? selectedRegion.timeZones : null

            onFocusChanged: {
                if (focus) {
                    timeZone.setSelectionIndex(0)
                }
            }

            onModelChanged: {
                if (model) {
                    timeZone.pSelectionIndex.translator.maximum = model.length - 1
                }
            }

            delegate: TimeZoneListEntry {
                text: modelData.city

                highlighted: ListView.isCurrentItem

                onPressed: forceActiveFocus()
                onClicked: {
                    timeZone.setSelectionIndex(index)
                    timeZone.selectCity()
                }
            }
        }
    }
}
