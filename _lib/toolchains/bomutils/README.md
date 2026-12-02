# bomutils

## Purpose & Current State

**Purpose**: This document provides context and technical details for the `bomutils` component (part
of `_toolchains`) within the LibScript ecosystem. Cross-platform open-source mkbom and lsbom
utilities for authoring and inspecting macOS Installer (.pkg) Bill-of-Materials files.

## Usage

_Note: libscript manages versions natively for this component._

This directory contains the installation and configuration scripts for **Apple Bill-of-Materials
Utilities (mkbom & lsbom)**. It is designed to be executed via the global `libscript.sh` router or
directly via `cli.sh`.

### Lifecycle & Usage

**Install / Uninstall:**

```sh
libscript install bomutils
libscript uninstall bomutils
```

**Start / Stop (if configured as a background service):**

```sh
libscript start bomutils
libscript stop bomutils
```

**Package (e.g., as a Docker container):**

```sh
libscript package-as docker bomutils
```

_Note: On Unix environments, you can also use `./cli.sh install bomutils`. On Windows, use
`libscript.cmd` or `cli.cmd`._

## Configuration Options

The following environment variables can be passed to the CLI (`--KEY=VALUE`) or exported before
running the setup script.

<!-- BEGIN_VARS -->

| Variable                  | Description                                                                                                                                       | Default            | Aliases/Examples |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------ | ---------------- |
| `BOMUTILS_INSTALL_METHOD` | How to install bomutils. 'libscript_native' uses isolated version dirs, 'system' uses OS package manager, and 'from-source' compiles from source. | `libscript_native` |                  |
| `BOMUTILS_VERSION`        | Specific version of bomutils to install.                                                                                                          | `0.2`              | latest, lts      |
| `BOMUTILS_DOWNLOAD_URL`   | Override URL for downloading bomutils binary or archive artifacts.                                                                                | `none`             |                  |
| `BOMUTILS_RELEASES_URL`   | Override URL for querying bomutils available remote releases.                                                                                     | `none`             |                  |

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
