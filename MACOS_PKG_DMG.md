# macOS Flat Package (`.pkg`) & Apple Disk Image (`.dmg`) Architecture & Operator Guide

This guide documents LibScript's native macOS Flat Package (`.pkg`) and Apple Disk Image (`.dmg`)
installer synthesis, distribution, signing, and air-gapped deployment architecture — the 1:1 macOS
counterpart to [WINDOWS_MSI.md](WINDOWS_MSI.md). For `--variant=distro` Homebrew (`brew` /
`Brewfile`) and MacPorts (`port`) reuse, see [CHOOSE_OFFICIAL_GUIDE.md](CHOOSE_OFFICIAL_GUIDE.md)
and [TODO_PLAN.md](TODO_PLAN.md).

## Overview

LibScript synthesizes enterprise-grade macOS `.pkg` and `.dmg` installers from any atomic `_lib/`
component list or declarative `packaging.json` stack manifest across macOS, Linux, FreeBSD, illumos,
and Windows build hosts:

- **Universal Dual-Architecture (`arm64` + `x86_64`)**: Generates
  `<installer-gui-script minSpecVersion="2">` distributions supporting Apple Silicon and Intel Macs
  with OS version and free-disk preflight checks.
- **Interactive GUI & 100% Unattended CLI Parity**: Supports Apple `Installer.app` wizard flows
  (Aqua light + `darkAqua` dark mode backgrounds, localized HTML/RTF EULAs, `<choices-outline>`
  `Customize` pane) alongside headless `installer -pkg ... -target / -applyChoiceChangesXML` + seed
  configuration files.
- **Three Connectivity & Distribution Modes**:
  1. **Online Mode A (`--online`, default)**: Self-contained harvested `libscript/` engine (~3–4 MB)
     resolving verified upstream runtimes and datastores at install time.
  2. **Online Mode B (`--online-remote-pkgs --pkg-base-url <https://...>`)**: Ultra-thin (~50 KB)
     streaming `.pkg` using native Apple `Distribution.xml` remote `<pkg-ref>` URLs so
     `Installer.app` and `installer(8)` fetch only selected component `.pkg`s on demand over HTTPS.
  3. **Air-Gapped Offline Mode (`--offline`)**: Self-contained multi-package archive partitioning
     hydrated macOS caches across 4 sub-packages (`engine.pkg`, `runtimes.pkg`, `databases.pkg`,
     `codebase.pkg`) with strict zero-network enforcement (`PROP_OFFLINE=1`,
     `LIBSCRIPT_FORCE_OFFLINE=1`, `PIP_NO_INDEX=1`, `npm_config_offline=true`).
- **Modular Component Reuse & Reference-Counted Daemons**: Shares common `launchd` services
  (`MySQL`, `Redis`, `MongoDB`, `PostgreSQL`, `Caddy`, `Nginx`, `Meilisearch`) across side-by-side
  stacks via `synthesis/macos/pkg_receipt_registry.json`, transactional rollback journals
  (`pkg_chainer`), and per-stack `receipts/<comp>/<app_id>.ref` reference counting.
- **Native `.dmg` Disk Images & Companion `.app` Bundles**: Wraps stack installers inside compressed
  `UDZO`/`ULFO` disk images complete with custom `.VolumeIcon.icns`, `600x400` Finder background
  canvas, AppleScript icon coordinates, UDIF Software License Agreement (SLA) prompts,
  `/Applications` drop-link, `<AppTitle>.app` management launcher, `.webloc` portal shortcuts, and
  reference-counted `Uninstall <AppTitle>.command`.
- **Zero External Interpreters & Cross-OS Compilation**: Compiles natively via Apple `pkgbuild` +
  `productbuild` + `hdiutil` on macOS, cross-compiles on Linux/BSD/illumos/Windows via atomic `T1`
  toolchains (`_lib/toolchains/bomutils`, `_lib/toolchains/xar`, `_lib/toolchains/libdmg-hfsplus`),
  or delegates to `vagrant/macos-14-arm64` via `--use-remote-macos`.

---

## Building `.pkg` and `.dmg` Installers

### Unified `package-as` CLI

```sh
# 1. Build an Online Mode A stack .pkg and .dmg
./libscript.sh package-as pkg workloads/apps/openedx --online --out dist/pkg/OpenEdX-Online.pkg
./libscript.sh package-as dmg workloads/apps/openedx --online --out dist/dmg/OpenEdX-Online.dmg

# 2. Build an Online Mode B ultra-thin remote-streaming .pkg
./libscript.sh package-as pkg workloads/apps/openedx \
  --online-remote-pkgs \
  --pkg-base-url "https://releases.example.org/macos/pkg" \
  --out dist/pkg/OpenEdX-Stream.pkg

# 3. Hydrate verified macOS cache and build an Air-Gapped Offline .pkg & .dmg
./synthesis/macos/hydrate_offline_cache.sh \
  --manifest workloads/apps/openedx/offline_bundle.macos.json \
  --platform darwin-arm64 \
  --cache-dir cache/macos-arm64
./libscript.sh package-as pkg workloads/apps/openedx \
  --offline --cache-dir cache/macos-arm64 \
  --out dist/pkg/OpenEdX-Offline.pkg
./libscript.sh package-as dmg workloads/apps/openedx \
  --offline --cache-dir cache/macos-arm64 \
  --out dist/dmg/OpenEdX-Offline.dmg

# 4. Build ad-hoc multi-component installers without a pre-authored stack directory
./libscript.sh package-as pkg --app-name "DataStack" --out dist/pkg/DataStack.pkg mysql 8.0 redis 7.0
./libscript.sh package-as dmg --app-name "DataStack" --out dist/dmg/DataStack.dmg mysql 8.0 redis 7.0
```

Equivalent Windows Batch commands work identically via `.\libscript.cmd package-as pkg ...` and
`.\libscript.cmd package-as dmg ...`.

---

## Operator Installation Workflows

### Interactive GUI Installation (`Installer.app` & `Finder`)

1. Double-click `<App>.dmg` in Finder (accepting the UDIF Software License Agreement prompt if
   configured).
2. Drag `<AppTitle>.app` to `/Applications` (or double-click `Install <AppTitle>.pkg` in `pkg-suite`
   layout).
3. Step through **Welcome** -> **Software License Agreement** -> **Customize** (toggle optional
   features) -> **Install**.

### Unattended Headless CLI Installation (`installer(8)`)

Every `.pkg` build emits a companion `<name>_choices.xml` (`ChoiceChangesXML`) file alongside the
`.pkg` (and inside `.dmg` volumes as `choices.xml`):

```sh
# Optional: write seed overrides (parsed safely without eval; secrets scrubbed from 0600 logs)
sudo mkdir -p "/Library/Application Support/openedx"
sudo tee "/Library/Application Support/openedx/seed.env" >/dev/null << 'EOF'
AGREE_ALL_LICENSES=1
PORT_CONFLICT_POLICY=fail
USER_DB_STRATEGY=local
MYSQL_ROOT_PASSWORD=StrongSecretPassword123
EOF
sudo chmod 0600 "/Library/Application Support/openedx/seed.env"

# Execute non-interactive installation with ChoiceChangesXML
sudo env AGREE_ALL_LICENSES=1 COMMAND_LINE_INSTALL=1 \
  installer -pkg dist/pkg/OpenEdX-Online.pkg \
  -target / \
  -applyChoiceChangesXML dist/pkg/OpenEdX-Online_choices.xml
```

> [!IMPORTANT] **Mandatory Multi-License Acceptance Guard:** Mirroring Windows MSI
> `CA_AbortNoLicense`, unattended CLI installations (`COMMAND_LINE_INSTALL=1`) strictly require
> `AGREE_ALL_LICENSES=1` (via environment variable or `seed.env`). Omitting `AGREE_ALL_LICENSES=1`
> aborts `preinstall` with exit code `64` prior to service mutation.

### Headless `.dmg` Mount & Install

```sh
./synthesis/macos/run_pkg_dmg.sh dist/dmg/OpenEdX-Online.dmg --headless --agree-licenses
```

### Reference-Counted Uninstallation & Data Preservation

```sh
# Preserve persistent databases in /Library/Application Support/<App>/data (default):
sudo "/Library/LibScript/openedx/Uninstall Open edX Platform.command" --yes

# Purge persistent databases and backups when refcount reaches 0:
sudo "/Library/LibScript/openedx/Uninstall Open edX Platform.command" --yes --purge-data
```

---

## 4-Subpackage Air-Gapped Partitioning (`--offline`)

Mirroring WiX's 4 embedded media cabinets (`DiskId` 1–4 in `WINDOWS_MSI.md`), offline macOS flat
packages split payloads across 4 component sub-packages inside the XAR Product archive:

| Sub-Package     | MSI Equivalent  | Contents                                                                 |
| :-------------- | :-------------- | :----------------------------------------------------------------------- |
| `engine.pkg`    | `engine.cab`    | Harvested `libscript/` engine, `pkg_chainer.sh`, `sql_provisioner.sh`    |
| `runtimes.pkg`  | `runtimes.cab`  | Verified macOS `darwin-arm64`/`darwin-x64` Python, Node.js, web binaries |
| `databases.pkg` | `databases.cab` | Verified macOS MySQL, PostgreSQL, Redis, MongoDB, Meilisearch archives   |
| `codebase.pkg`  | `codebase.cab`  | Application source archive, universal `.whl` wheels, and MFE assets      |

Validate an offline build end-to-end against the 5-point Enterprise Air-Gapped Checklist using:

```sh
./synthesis/macos/verify_offline_macos.sh --pkg dist/pkg/OpenEdX-Offline.pkg --dmg dist/dmg/OpenEdX-Offline.dmg
```

---

## Code Signing, Notarization & Stapling

Pass Apple Developer credentials via CLI flags or environment variables:

```sh
./synthesis/macos/build_dmg.sh workloads/apps/openedx \
  --online \
  --app-sign-identity "Developer ID Application: Example Corp (TEAMID1234)" \
  --sign-identity "Developer ID Installer: Example Corp (TEAMID1234)" \
  --notarize-profile "AC_NOTARY_KEYCHAIN_PROFILE" \
  --out dist/dmg/OpenEdX-Signed.dmg
```

1. `create_app_bundle.sh` signs `<AppTitle>.app` with `codesign --force --deep --options runtime`.
2. `build_pkg.sh` signs the flat `.pkg` archive with `productsign --sign`.
3. `build_dmg.sh` signs the compressed `.dmg`, submits to Apple Notary Service via
   `xcrun notarytool submit --wait`, and staples the offline Gatekeeper ticket via
   `xcrun stapler staple`.

---

## Structural Validation & Cross-OS Verification

Every generated `.pkg` and `.dmg` can be statically and structurally audited via:

```sh
./devtools/audit/pkg_dmg_validation.sh dist/pkg/OpenEdX-Online.pkg --mode online
./devtools/audit/pkg_dmg_validation.sh dist/dmg/OpenEdX-Online.dmg --mode online --dmg-layout pkg-suite

# Compare cross-OS bomutils+xar output against native Apple productbuild
./synthesis/macos/compare_cross_native_pkg.sh --target synthesis/macos/specs/gitea.packaging.json --fast-smoke
```
