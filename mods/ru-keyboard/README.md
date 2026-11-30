# Russian DJ UI + RU/EN Keyboard for PRIME 4

Version **0.2.0**, for original **Denon DJ PRIME 4 (JC11)** with **EngineX OS 5.3.0.5 r1** and the included English UI pack.

This Mod Hub package adds selected Russian device labels/dialogs and keeps the established on-screen RU/EN keyboard.

## Features

- Russian labels and messages for translated QML resources; common DJ terms remain in English where they are the clearest choice.
- RU/EN keyboard with 33 Cyrillic letters, «Ё», symbols, digits and Shift. Track metadata and names are not translated.
- Translation of the large main QML window uses a short reversible lifecycle script: it checks the exact base hash, keeps the original, installs an atomically copied resource and restores it when disabled.
- The other QML files use the existing Mod Hub overlay and its backups. No firmware image or signature is modified.

## Install and remove

Upload the archive in EngineX Mod Hub, enable **Russian DJ UI + RU/EN Keyboard**, stop playback and restart Engine UI. To remove it, disable the mod and restart Engine UI. See the project [installation guide](https://github.com/matweykin/denon-prime4-stems-ru-keyboard/blob/main/INSTALL.md).

## Compatibility and limits

Built from the signed EngineX 5.3.0.5 r1 PRIME 4 UI pack. Other models and versions are unsupported. The lifecycle installer refuses to change the main window if its hash differs or another mod overlays the same resource. Text inside Engine's closed C++ code is unchanged. This v0.2.0 translation has not yet been confirmed on the physical user's deck.

The keyboard QML was first confirmed on one physical PRIME 4 in 0.1.0.

EngineX OS and the Mod Hub belong to [Cd1s / EngineX-OS](https://github.com/Cd1s/EngineX-OS). This derivative is GPL-3.0-only.
