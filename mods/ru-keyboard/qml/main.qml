// Copyright (C) 2021 The Qt Company Ltd.
// SPDX-License-Identifier: GPL-3.0-only
// English layout derived from Engine OS 5.3.0's Qt-licensed layout.
// Local RU/EN extension. See README.md for provenance and limitations.

import QtQuick
import QtQuick.VirtualKeyboard
import QtQuick.VirtualKeyboard.Components
import QtQuick.Layouts

KeyboardLayoutLoader {
    id: loader
    // The state belongs to InputPanel, so symbols/numbers/hide cannot reset it.
    // No file writes, timers, network, database changes or audio hooks.
    readonly property bool scHasState: typeof keyboard.parent.scKeyboardRussian === "boolean"
    readonly property bool scLatinOnly: !!(InputContext.inputMethodHints &
        (Qt.ImhLatinOnly | Qt.ImhEmailCharactersOnly | Qt.ImhUrlCharactersOnly |
         Qt.ImhDigitsOnly | Qt.ImhFormattedNumbersOnly | Qt.ImhDialableCharactersOnly))
    readonly property bool scCanSwitch: scHasState && !scLatinOnly
    readonly property bool scRussian: scCanSwitch && keyboard.parent.scKeyboardRussian
    function scToggleLanguage() {
        if (scCanSwitch)
            keyboard.parent.scKeyboardRussian = !keyboard.parent.scKeyboardRussian
    }
    sourceComponent: scRussian ? russianLayout : englishLayout
    Component {
        id: englishLayout
        KeyboardLayout {
            inputMode: InputEngine.InputMode.Latin
            keyWeight: 160
            KeyboardRow {
                Key {
                    key: Qt.Key_Q
                    text: "q"
                }
                Key {
                    key: Qt.Key_W
                    text: "w"
                }
                Key {
                    key: Qt.Key_E
                    text: "e"
                    alternativeKeys: "êëèeé"
                }
                Key {
                    key: Qt.Key_R
                    text: "r"
                    alternativeKeys: "ŕrř"
                }
                Key {
                    key: Qt.Key_T
                    text: "t"
                    alternativeKeys: "ţtŧť"
                }
                Key {
                    key: Qt.Key_Y
                    text: "y"
                    alternativeKeys: "ÿyýŷ"
                }
                Key {
                    key: Qt.Key_U
                    text: "u"
                    alternativeKeys: "űūũûuüúù"
                }
                Key {
                    key: Qt.Key_I
                    text: "i"
                    alternativeKeys: "îïīĩiíì"
                }
                Key {
                    key: Qt.Key_O
                    text: "o"
                    alternativeKeys: "œøõôoöóò"
                }
                Key {
                    key: Qt.Key_P
                    text: "p"
                }
                BackspaceKey {}
            }
            KeyboardRow {
                FillerKey {
                    weight: 56
                }
                Key {
                    key: Qt.Key_A
                    text: "a"
                    alternativeKeys: "åãâaäáà"
                }
                Key {
                    key: Qt.Key_S
                    text: "s"
                    alternativeKeys: "šsşś"
                }
                Key {
                    key: Qt.Key_D
                    text: "d"
                    alternativeKeys: "dđď"
                }
                Key {
                    key: Qt.Key_F
                    text: "f"
                }
                Key {
                    key: Qt.Key_G
                    text: "g"
                    alternativeKeys: "ġgģĝğ"
                }
                Key {
                    key: Qt.Key_H
                    text: "h"
                }
                Key {
                    key: Qt.Key_J
                    text: "j"
                }
                Key {
                    key: Qt.Key_K
                    text: "k"
                }
                Key {
                    key: Qt.Key_L
                    text: "l"
                    alternativeKeys: "ĺŀłļľl"
                }
                EnterKey {
                    weight: 283
                }
            }
            KeyboardRow {
                keyWeight: 156
                ShiftKey {}
                Key {
                    key: Qt.Key_Z
                    text: "z"
                    alternativeKeys: "zžż"
                }
                Key {
                    key: Qt.Key_X
                    text: "x"
                }
                Key {
                    key: Qt.Key_C
                    text: "c"
                    alternativeKeys: "cçċčć"
                }
                Key {
                    key: Qt.Key_V
                    text: "v"
                }
                Key {
                    key: Qt.Key_B
                    text: "b"
                }
                Key {
                    key: Qt.Key_N
                    text: "n"
                    alternativeKeys: "ņńnñň"
                }
                Key {
                    key: Qt.Key_M
                    text: "m"
                }
                Key {
                    key: Qt.Key_Comma
                    text: ","
                    alternativeKeys: "-;—"
                }
                Key {
                    key: Qt.Key_Period
                    text: "."
                    alternativeKeys: "¡!.:?¿"
                }
                ShiftKey {
                    weight: 204
                }
            }
            KeyboardRow {
                keyWeight: 154
                SymbolModeKey {
                    weight: 217
                }
                Key {
                    objectName: "ru-en-switch"
                    weight: 217
                    functionKey: true
                    noModifier: true
                    enabled: loader.scCanSwitch
                    displayText: "RU"
                    onClicked: loader.scToggleLanguage()
                }
                SpaceKey {
                    weight: 864
                }
                Key {
                    key: Qt.Key_Apostrophe
                    text: "'"
                    alternativeKeys: "`'\""
                }
                HideKeyboardKey {
                    weight: 204
                }
            }
        }
    }
    Component {
        id: russianLayout
        KeyboardLayout {
            inputMode: InputEngine.InputMode.Latin
            keyWeight: 160
            KeyboardRow {
                Key { text: "й" }
                Key { text: "ц" }
                Key { text: "у" }
                Key { text: "к" }
                Key { text: "е" }
                Key { text: "н" }
                Key { text: "г" }
                Key { text: "ш" }
                Key { text: "щ" }
                Key { text: "з" }
                Key { text: "х" }
                Key { text: "ъ" }
                BackspaceKey {}
            }
            KeyboardRow {
                Key { text: "ф" }
                Key { text: "ы" }
                Key { text: "в" }
                Key { text: "а" }
                Key { text: "п" }
                Key { text: "р" }
                Key { text: "о" }
                Key { text: "л" }
                Key { text: "д" }
                Key { text: "ж" }
                Key { text: "э" }
                EnterKey { weight: 283 }
            }
            KeyboardRow {
                ShiftKey {}
                Key { text: "я" }
                Key { text: "ч" }
                Key { text: "с" }
                Key { text: "м" }
                Key { text: "и" }
                Key { text: "т" }
                Key { text: "ь" }
                Key { text: "б" }
                Key { text: "ю"; weight: 176 }
                Key { key: Qt.Key_Comma; text: "," }
                Key { key: Qt.Key_Period; text: "." }
                ShiftKey { weight: 204 }
            }
            KeyboardRow {
                keyWeight: 154
                SymbolModeKey { weight: 217; displayText: "?123" }
                Key {
                    objectName: "ru-en-switch"
                    weight: 217
                    functionKey: true
                    noModifier: true
                    enabled: loader.scCanSwitch
                    displayText: "EN"
                    onClicked: loader.scToggleLanguage()
                }
                SpaceKey { weight: 864 }
                // Keep all 33 letters directly reachable without squeezing the
                // 12-letter top row. Apostrophe remains on the symbols page.
                Key { text: "ё" }
                HideKeyboardKey { weight: 204 }
            }
        }
    }
}
