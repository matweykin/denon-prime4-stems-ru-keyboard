// Run from the audited EngineX checkout:
// go run ../tests/mod_manager_check.go ../dist/ru-keyboard-0.1.1.tar.gz
// All manager writes stay in a temporary directory, never on a deck.
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"

	"github.com/Cd1s/EngineX-OS/pkg/mods"
)

func must(err error) {
	if err != nil {
		panic(err)
	}
}
func main() {
	if len(os.Args) != 2 {
		panic("expected archive path")
	}
	archive, err := os.ReadFile(os.Args[1])
	must(err)
	dir, err := os.MkdirTemp("", "denon-mod-check-")
	must(err)
	defer os.RemoveAll(dir)
	ui := filepath.Join(dir, "ui")
	manager := mods.NewManager(filepath.Join(dir, "media"), ui)
	mod, err := manager.InstallArchive(bytes.NewReader(archive))
	must(err)
	if !mod.Valid || mod.Enabled || mod.QMLCount != 3 || mod.ID != "ru-keyboard" {
		panic(fmt.Sprintf("unexpected installed mod: %+v", mod))
	}
	raw, err := os.ReadFile(filepath.Join(mod.Dir, "mod.json"))
	must(err)
	var manifest mods.Manifest
	must(json.Unmarshal(raw, &manifest))
	must(mods.ValidateMod(mod.Dir, &manifest))
	must(manager.SetModEnabled(mod.ID, true))
	must(manager.ApplyActiveOverlay(""))
	for src, dst := range manifest.QMLFiles {
		want, err := os.ReadFile(filepath.Join(mod.Dir, src))
		must(err)
		got, err := os.ReadFile(filepath.Join(ui, "mods-overlay", dst))
		must(err)
		if !bytes.Equal(want, got) {
			panic("overlay differs: " + dst)
		}
	}
	must(manager.SetModEnabled(mod.ID, false))
	must(manager.ApplyActiveOverlay(""))
	if _, err := os.Stat(filepath.Join(ui, "mods-overlay")); !os.IsNotExist(err) {
		panic("disabled overlay was not removed")
	}
	fmt.Println("PASS: upstream Mod Hub install, validation, enable, 3 exact overlays, disable and overlay removal")
}
