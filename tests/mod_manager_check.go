// Run from the audited EngineX checkout:
// go run ../tests/mod_manager_check.go ../dist/ru-keyboard-0.2.0.tar.gz
// All manager writes stay in a temporary directory, never on a deck. The
// device-only lifecycle script is deliberately not enabled on the host Mac.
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
	if !mod.Valid || mod.Enabled || mod.QMLCount < 100 || mod.ID != "ru-keyboard" {
		panic(fmt.Sprintf("unexpected installed mod: %+v", mod))
	}
	raw, err := os.ReadFile(filepath.Join(mod.Dir, "mod.json"))
	must(err)
	var manifest mods.Manifest
	must(json.Unmarshal(raw, &manifest))
	must(mods.ValidateMod(mod.Dir, &manifest))
	if manifest.Script != "install-ui.sh" {
		panic("missing reversible native UI pack installer")
	}
	if len(manifest.QMLFiles) != mod.QMLCount {
		panic("manifest QML count differs from the installed package")
	}
	for src, dst := range manifest.QMLFiles {
		want, err := os.ReadFile(filepath.Join(mod.Dir, src))
		must(err)
		if len(want) == 0 {
			panic("empty resource: " + dst)
		}
	}
	large, err := os.ReadFile(filepath.Join(mod.Dir, "native-pack/Skins/Embedded/EmbeddedMain.qml"))
	must(err)
	if len(large) <= 512*1024 {
		panic("expected the separately installed large QML resource")
	}
	if _, err := os.Stat(filepath.Join(ui, "mods-overlay")); !os.IsNotExist(err) {
		panic("the package unexpectedly activated during validation")
	}
	fmt.Printf("PASS: upstream Mod Hub install and validation, %d QML overlays, reversible pack resource present\n", mod.QMLCount)
}
