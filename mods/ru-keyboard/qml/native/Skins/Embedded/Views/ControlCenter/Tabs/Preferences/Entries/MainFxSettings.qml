import QtQuick 2.12
import QtQml.Models 2.12
import "Base"

SectionWithModel {
    label: (Math.scI18n ? Math.scI18n.t("BPM-эффекты") : "BPM-эффекты")

    model: ObjectModel {}
}
