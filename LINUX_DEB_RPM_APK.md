# Linux Binary Package (`.deb`, `.rpm`, `.apk`) & Meta-Package Architecture Guide

This guide documents LibScript's native and cross-OS Debian (`.deb`), Red Hat / Rocky / Fedora
(`.rpm`), and Alpine Linux (`.apk`) binary package, multi-package suite, repository index, and
air-gapped deployment architecture — the 1:1 Linux counterpart to [WINDOWS_MSI.md](WINDOWS_MSI.md)
and [MACOS_PKG_DMG.md](MACOS_PKG_DMG.md). For `--variant=distro` / `--variant=distro-backing` native
`Depends:` / `Requires:` / `depend =` synthesis across Debian/Ubuntu, Rocky, and Alpine, see
[CHOOSE_OFFICIAL_GUIDE.md](CHOOSE_OFFICIAL_GUIDE.md) and [TODO_PLAN.md](TODO_PLAN.md).

## Overview

LibScript compiles genuine, spec-compliant binary `.deb`, `.rpm`, and `.apk` packages directly on
disk from any atomic `_lib/` component list or declarative `packaging.json` stack manifest across
Linux, macOS, Windows, FreeBSD, and illumos build hosts:

- **Zero-Dependency ISO C11 Cross-OS Binary Packers (`synthesis/linux/src/`)**:
  - `ls-deb-pack` (`deb_packer.c`): Generates and inspects System V / Debian 2.0 `ar` (`!<arch>\n`)
    archives containing `debian-binary`, `control.tar.gz`, and `data.tar.gz` with deterministic root
    (`0:0`) ownership and timestamps.
  - `ls-rpm-pack` (`rpm_packer.c`): Generates and inspects genuine RPM v4 (`0xedabeedb` Lead +
    `0x8eade801` Signature Header with tag `62` region + `0x8eade801` Metadata Header with tag `63`
    immutable region, SHA-256 header digest, `DIRINDEXES`/`BASENAMES`/`DIRNAMES`,
    `%config(noreplace)`, `%license`, `REQUIRES`/`PROVIDES`, and `%pre`/`%post`/`%preun`/`%postun`
    scriptlets + SVR4 `070701` `cpio.gz` payload).
  - `ls-apk-pack` (`apk_packer.c`): Generates and inspects genuine multi-stream Alpine APKv2
    archives (`[.SIGN.RSA.<key>.tar.gz ||] control.tar.gz (no-EOF) || data.tar.gz`), computing exact
    SHA-256 `datahash` and SHA-1 `APKINDEX` digests.
- **Multi-Package & Meta-Package Coordination (`suite_orchestrator`)**:
  - For a multi-component project (e.g. `{redis, nginx, python, my_server_api, postgres}`),
    LibScript emits dedicated reusable component packages (`libscript-redis`, `libscript-nginx`,
    `libscript-python`, `libscript-postgres`), dedicated custom workload packages
    (`my-server-api-core`), and a coordinating `<app>-meta` meta-package (`Depends:` in `.deb`,
    `Requires:` in `.rpm`, `depend =` in `.apk`) so `apt install ./my-server-api-meta*.deb`,
    `dnf install ./my-server-api-meta*.rpm`, or
    `apk add --allow-untrusted ./my-server-api-meta*.apk` resolves and starts the entire stack
    cleanly.
- **Three Connectivity & Distribution Modes**:
  1. **Online Mode A (`--online`, default)**: Self-contained harvested `libscript/` engine resolving
     verified upstream runtimes and datastores at install time.
  2. **Online Mode B (`--online-remote-repo --repo-base-url <https://...>`)**: Ultra-thin (~15 KB)
     repository bootstrap package installing `/etc/apt/sources.list.d/libscript-<app>.list` + GPG
     keyring (`.deb`), `/etc/yum.repos.d/libscript-<app>.repo` + GPG key (`.rpm`), or
     `/etc/apk/keys/*` + repository entry (`.apk`).
  3. **Air-Gapped Offline Mode (`--offline`)**: Partitions hydrated caches across 4 sub-packages
     (`<app>-engine`, `<app>-runtimes`, `<app>-databases`, `<app>-codebase`) coordinated by
     `<app>-meta`, enforcing `PROP_OFFLINE=1`, `LIBSCRIPT_FORCE_OFFLINE=1`, `PIP_NO_INDEX=1`, and
     `npm_config_offline=true`, audited by `synthesis/linux/verify_offline_linux.{sh,cmd}`.
- **Reference-Counted Multi-Tenant Lifecycle & Safe Data Preservation**:
  - Tracks per-stack consumers in `/var/lib/libscript/receipts/<comp>/<app_id>.ref`
    (`synthesis/linux/pkg_chainer.{sh,cmd}`), unwinding partial failures in strict LIFO order while
    never stopping `PREEXISTING=1` shared daemons (`postgres`, `redis`, `nginx`).
  - Standard uninstallation (`apt remove`, `dnf remove`, `apk del`) stops the daemon at
    `refcount == 0` while preserving `/var/lib/libscript/<comp>/data`; destructive data deletion
    requires `dpkg --purge` / `apt purge` or explicit `--purge-data`.
- **Interactive Debconf TUI + Unattended `AGREE_ALL_LICENSES=1` Compliance**:
  - Harvests all transitive `_lib/` component licenses into machine-readable Debian DEP-5
    `/usr/share/doc/<pkg>/copyright` and `/usr/share/licenses/<pkg>/LICENSE` (`%license`), embeds
    interactive Debian `debconf` `config`/`templates` (`whiptail`/`dialog` wizard), emits companion
    `<name>_preseed.cfg` and `<name>_seed.env.example` files, aborts unaccepted non-interactive
    installs with exit code `64`, and scrubs credentials from `0600`
    `/var/log/libscript/<app>/install.log`.

---

## Building `.deb`, `.rpm`, and `.apk` Suites

### Unified `package-as` CLI

```sh
# 1. Build a multi-package + meta-package suite + APT/DNF/APK repository from CLI component pairs
./libscript.sh package-as deb \
  --app-name "My Server API" --app-version "1.2.0" \
  --out-dir dist/deb --multi-package --with-repo \
  redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16

./libscript.sh package-as rpm \
  --app-name "My Server API" --app-version "1.2.0" \
  --out-dir dist/rpm --multi-package --with-repo \
  redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16

./libscript.sh package-as apk \
  --app-name "My Server API" --app-version "1.2.0" \
  --out-dir dist/apk --multi-package --with-repo \
  redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16

# 2. Build from a declarative stack manifest (Online, Remote-Repo, or Air-Gapped Offline)
./libscript.sh package-as deb synthesis/linux/specs/my_server_api_stack.packaging.json --out-dir dist/deb --with-repo
./libscript.sh package-as rpm workloads/apps/openedx --online-remote-repo --repo-base-url "https://pkgs.example.org/linux"
./synthesis/linux/hydrate_offline_cache.sh --manifest workloads/apps/openedx/offline_bundle.linux.json --cache-dir cache/linux-x64
./libscript.sh package-as apk workloads/apps/openedx --offline --cache-dir cache/linux-x64 --out dist/apk/openedx-offline.apk
```

Equivalent Windows Batch commands run identically via
`.\libscript.cmd package-as {deb,rpm,apk} ...`.

---

## Validation & Verification Suite

```sh
# Structural header, control/metadata, DEP-5/%license, datahash, and ShellCheck auditor
./devtools/audit/linux_pkg_validation.sh dist/deb/pool/main/my-server-api_1.2.0-online_amd64.deb --mode online --require-guards

# End-to-end automated test suites
./tests/test_linux_pkg_generation.sh
./tests/test_generic_linux_pkg_generation.sh
./tests/test_modular_linux_pkg_reuse.sh
./tests/test_linux_pkg_multi_license.sh
./tests/test_archive_extract_linux_pkg.sh
```
