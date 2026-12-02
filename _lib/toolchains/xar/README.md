# xar

## Purpose & Current State

**Purpose**: This document provides context and technical details for the `xar` component (part of
`_toolchains`) within the LibScript ecosystem. Cross-platform eXtensible ARchiver (xar) toolchain
for packing, inspecting, and extracting Apple macOS Flat Packages (.pkg).

## Usage

_Note: libscript manages versions natively for this component._

This directory contains the installation and configuration scripts for **eXtensible ARchiver
(xar)**. It is designed to be executed via the global `libscript.sh` router or directly via
`cli.sh`.

### Lifecycle & Usage

**Install / Uninstall:**

```sh
libscript install xar
libscript uninstall xar
```

**Start / Stop (if configured as a background service):**

```sh
libscript start xar
libscript stop xar
```

**Package (e.g., as a Docker container):**

```sh
libscript package-as docker xar
```

_Note: On Unix environments, you can also use `./cli.sh install xar`. On Windows, use
`libscript.cmd` or `cli.cmd`._

## Configuration Options

The following environment variables can be passed to the CLI (`--KEY=VALUE`) or exported before
running the setup script.

<!-- BEGIN_VARS -->

| Variable             | Description                                                                                                                                  | Default            | Aliases/Examples |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- | ------------------ | ---------------- |
| `XAR_INSTALL_METHOD` | How to install xar. 'libscript_native' uses isolated version dirs, 'system' uses OS package manager, and 'from-source' compiles from source. | `libscript_native` |                  |
| `XAR_VERSION`        | Specific version of xar to install.                                                                                                          | `1.6.1`            | latest, lts      |
| `XAR_DOWNLOAD_URL`   | Override URL for downloading xar binary or archive artifacts.                                                                                | `none`             |                  |
| `XAR_RELEASES_URL`   | Override URL for querying xar available remote releases.                                                                                     | `none`             |                  |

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
