# libdmg-hfsplus

## Purpose & Current State

**Purpose**: This document provides context and technical details for the `libdmg-hfsplus` component
(part of `_toolchains`) within the LibScript ecosystem. Portable C toolchain providing dmg and
hfsplus utilities for cross-platform compressed UDIF/UDZO Apple Disk Image (.dmg) synthesis and
extraction.

## Usage

_Note: libscript manages versions natively for this component._

This directory contains the installation and configuration scripts for **libdmg-hfsplus
(Cross-Platform DMG & HFS+ Toolchain)**. It is designed to be executed via the global `libscript.sh`
router or directly via `cli.sh`.

### Lifecycle & Usage

**Install / Uninstall:**

```sh
libscript install libdmg-hfsplus
libscript uninstall libdmg-hfsplus
```

**Start / Stop (if configured as a background service):**

```sh
libscript start libdmg-hfsplus
libscript stop libdmg-hfsplus
```

**Package (e.g., as a Docker container):**

```sh
libscript package-as docker libdmg-hfsplus
```

_Note: On Unix environments, you can also use `./cli.sh install libdmg-hfsplus`. On Windows, use
`libscript.cmd` or `cli.cmd`._

## Configuration Options

The following environment variables can be passed to the CLI (`--KEY=VALUE`) or exported before
running the setup script.

<!-- BEGIN_VARS -->

| Variable                        | Description                                                                                                                                             | Default            | Aliases/Examples |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------ | ---------------- |
| `LIBDMG_HFSPLUS_INSTALL_METHOD` | How to install libdmg-hfsplus. 'libscript_native' uses isolated version dirs, 'system' uses OS package manager, and 'from-source' compiles from source. | `libscript_native` |                  |
| `LIBDMG_HFSPLUS_VERSION`        | Specific version of libdmg-hfsplus to install.                                                                                                          | `0.1.0`            | latest, lts      |
| `LIBDMG_HFSPLUS_DOWNLOAD_URL`   | Override URL for downloading libdmg-hfsplus binary or archive artifacts.                                                                                | `none`             |                  |
| `LIBDMG_HFSPLUS_RELEASES_URL`   | Override URL for querying libdmg-hfsplus available remote releases.                                                                                     | `none`             |                  |

Global framework variables (such as `LIBSCRIPT_HOME`, `LIBSCRIPT_CACHE_DIR`, `LIBSCRIPT_OFFLINE`,
and `LIBSCRIPT_DEFAULT_INSTALL_METHOD`) are documented in `engine/common/README.md`.
<!-- END_VARS -->

## Architecture

- `setup.sh`: The main entrypoint that resolves the OS and invokes the correct script.
- `setup_generic.sh`: Fallback installation logic and native version manager operations.
- `test.sh` / `test.cmd`: Verification scripts to ensure the component is installed and functioning
  correctly.
- `vars.schema.json`: The schema definition for the CLI arguments.

## Variables

See `vars.schema.json` for details on available variables.

## Platform Support

<!-- BEGIN_PLATFORMS -->

- Linux
- macOS
- Windows

<!-- END_PLATFORMS -->
