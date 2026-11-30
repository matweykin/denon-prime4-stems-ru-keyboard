import QtQuick 2.12
import "Base"

PrefsConditionalEntry {
    active: Config.audio.hasPlaylistDeck
    sourceComponent: TimeSliderEntry {
        text: (Math.scI18n ? Math.scI18n.t("Время кроссфейда Playlist Deck") : "Время кроссфейда Playlist Deck")
        prop: Planck.getProperty("/Client/Librarian/PlaylistDeck/CrossfadeTime")
    }
}
