import QtQuick 2.0
import StateMap 1.0
import Planck 1.0

Item {
    Repeater {
        model: Planck.getProperty("/GUI/Decks/Decks").translator.entries
        Item {
            readonly property QObjProperty pShowFileLoadError: Planck.getProperty(
                "/Engine/Deck%1/Track/ShowFileLoadError".arg(modelData)
            )

            Connections {
                target: pShowFileLoadError.translator
                function onStateChanged() {
                    let errorCode = pShowFileLoadError.translator.unnormalized
                    if (errorCode === TrackDeckControlLoadWorker.SUCCESS) {
                        return
                    }

                    let message = (() => {
                        switch (errorCode) {
                            case TrackDeckControlLoadWorker.FILE_TOO_BIG:
                                return "This file is too large to load via network.<br>Load the track in the source player to play it."
                            case TrackDeckControlLoadWorker.FAILED_TO_OPEN_LOCAL_FILE:
                                return "Could not load via network."
                            case TrackDeckControlLoadWorker.READER_CREATION_TIMEOUT:
                                return "Failed to open file within appropriate time."
                            case TrackDeckControlLoadWorker.FAILED_TO_READ_TRACKDATA:
                                return "Failed to process track information."
                            case TrackDeckControlLoadWorker.FAILED_TO_CREATE_READER:
                                return "File may be corrupt or format is unsupported."
                            case TrackDeckControlLoadWorker.FILE_DOES_NOT_EXIST:
                                return "File unavailable."
                            case TrackDeckControlLoadWorker.STREAMING_FILE_NOT_AVAILABLE:
                                return "Error code LN109299"
                            default:
                                return "Unspecified Error"
                        }
                    })()
                    let messageObject = {
                        id: `FileLoadErrorMessageBox Deck${modelData}`,
                        type: Prompt.Warning,
                        title: (Math.scI18n ? Math.scI18n.t("Не удалось загрузить трек") : "Не удалось загрузить трек"),
                        message: message,
                        options: Prompt.Ok,
                    }
                    PlanckGUI.views.prompts.post(messageObject)
                    pShowFileLoadError.translator.unnormalized = TrackDeckControlLoadWorker.SUCCESS
                }
            }
        }
    }
}
