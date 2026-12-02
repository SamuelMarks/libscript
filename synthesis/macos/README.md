# macOS `.pkg` & `.dmg` Packaging Infrastructure (`synthesis/macos/`)

## Overview

`synthesis/macos/` contains the templates, zero-dependency branding generators, offline cache
hydrators, modular component builders, transactional receipt reference-counters, and cross-OS disk
image synthesizers for macOS Flat Packages (`.pkg`) and Apple Disk Images (`.dmg`) — mirroring
`synthesis/msi/` with 1:1 POSIX `/bin/sh` and Windows Batch (`.cmd`) parity.

## Directory Contents

- **Stack & Batch Builders**:
  - `build_pkg.{sh,cmd}`: Compiles declarative `packaging.json` stacks into flat XAR Product `.pkg`
    archives (`--online`, `--online-remote-pkgs`, `--offline`) via native `pkgbuild`/`productbuild`,
    cross-OS `bomutils`+`xar`, or `--use-remote-macos`.
  - `build_dmg.{sh,cmd}`: Stages `.VolumeIcon.icns`, `.background/dmg_background.png`,
    `<AppTitle>.app`, `Install <AppTitle>.pkg`, `/Applications` symlink, `choices.xml`, `Licenses/`,
    `.webloc` shortcuts, and `Uninstall <AppTitle>.command`, attaches UDIF SLA resources, and emits
    compressed `UDZO`/`ULFO` `.dmg` images via `hdiutil` or `libdmg-hfsplus`/`xorriso`.
  - `build.{sh,cmd}`: Unified batch builder (`--online-only`, `--offline-only`,
    `--format pkg|dmg|both`).
  - `create_installer_from_json.{sh,cmd}`: Synthesizes deterministic execution plans and macOS build
    scripts directly from `libscript.json`.
- **Declarative Manifest & Bundle Generators**:
  - `template_pkg.{sh,cmd}`: Emits `<installer-gui-script minSpecVersion="2">` `Distribution.xml`,
    normalized macOS folder paths (`directories.env`), and unattended `<out>_choices.xml`
    (`ChoiceChangesXML`).
  - `template_dmg.{sh,cmd}`: Generates Finder AppleScript window layout descriptors and volume
    metadata.
  - `create_app_bundle.{sh,cmd}`: Synthesizes `<AppTitle>.app` (`Info.plist`, `PkgInfo`, `app.icns`,
    `Contents/MacOS/launcher`) and reference-count-aware `Uninstall <AppTitle>.command`.
  - `launch_browser_macos.{sh,cmd}`: Console-user `open` launcher with headless `.webloc` XML
    fallback.
- **Zero-Dependency Branding & Offline Cache**:
  - `synthesize_branding.{sh,cmd}`: Pure POSIX `sh`/`awk` + `.cmd` generator emitting valid PNG
    installer/DMG backgrounds (Aqua light, `darkAqua`, Finder canvas), `.icns` icon containers,
    localized `en.lproj` HTML/RTF pages, and UDIF SLA descriptors without Python or ImageMagick.
  - `hydrate_offline_cache.{sh,cmd}`: Downloads, SHA-256-verifies (`--verify-only`), and prunes
    macOS (`darwin-arm64` / `darwin-x64`) offline caches.
  - `verify_offline_macos.{sh,cmd}`: 5-point Air-Gapped Enterprise macOS `.pkg`/`.dmg` Checklist
    verifier.
- **Modular Component Reuse & Logical Provisioning**:
  - `pkg_receipt_registry.json` & `pkg_receipt_registry.schema.json`: Canonical
    `org.libscript.component.*` package IDs, `launchd` labels, prefixes, data paths, and cross-links
    to `synthesis/msi/guid_registry.json`.
  - `template_component_pkg.{sh,cmd}` & `build_component_pkg.{sh,cmd}`: Standalone modular component
    `.pkg` manifest generator and compiler.
  - `pkg_chainer.{sh,cmd}`: Transactional component orchestrator, LIFO rollback journal preserving
    `PREEXISTING=1` services, and shared `receipts/<comp>/<app_id>.ref` reference counter.
  - `sql_provisioner.{sh,cmd}`: Logical database tenant & reverse-proxy virtual host provisioner.
- **Cross-OS Vagrant & A/B Verification**:
  - `compile_macos_remote.{sh,cmd}`, `spin_up_vagrant.{sh,cmd}`, `build_on_vagrant.{sh,cmd}`: Remote
    compilation and clean-guest build helpers targeting `vagrant/macos-14-arm64`.
  - `compare_cross_native_pkg.{sh,cmd}`: Structural A/B comparator diffing `bomutils`+`xar` output
    against Apple `productbuild`.
  - `detect_runtimes.{sh,cmd}` & `run_pkg_dmg.{sh,cmd}`: Host runtime detector and
    interactive/headless `.pkg`/`.dmg` runner.
