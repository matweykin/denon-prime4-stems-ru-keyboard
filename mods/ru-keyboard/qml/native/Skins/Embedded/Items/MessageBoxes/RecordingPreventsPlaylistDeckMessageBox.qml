// Copyright 2021 inMusic Brands, inc. All rights reserved.

import QtQuick 2.15
import Planck 1.0

Loader {
    active: PlanckGUI.views.playlistDeck
    sourceComponent: Item {
        Connections {
            target: PlanckGUI.views.playlistDeck.playlist
            function onPlayPreventedByRecording() {
                let messageObject = {
                    id: "RecordingPreventsPlaylistDeck",
                    type: Prompt.Warning,
                    message: (Math.scI18n ? Math.scI18n.t("Нельзя включить Playlist Deck во время записи.") : "Нельзя включить Playlist Deck во время записи."),
                    options: Prompt.Ok,
                }
                PlanckGUI.views.prompts.post(messageObject)
            }
        }
    }
}
