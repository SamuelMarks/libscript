# Modular macOS `.pkg` & `.dmg` Architecture (`ARCHITECTURE_MODULAR_PKG_DMG.md`)

## Overview

This specification defines LibScript's modular macOS Flat Package (`.pkg`) and Apple Disk Image
(`.dmg`) deployment model — the macOS architectural counterpart to
[synthesis/msi/ARCHITECTURE_MODULAR_MSI.md](../msi/ARCHITECTURE_MODULAR_MSI.md) and
[synthesis/msi/ARCHITECTURE_LOGICAL_PROVISIONING.md](../msi/ARCHITECTURE_LOGICAL_PROVISIONING.md).

---

## 1. Package Topology & Chaining

LibScript supports three declarative topologies in `packaging.json`:

1. **`standalone`**: Single self-contained application stack with embedded `libscript/` engine.
2. **`modular_component`**: Atomic service/runtime `.pkg` (`org.libscript.component.<name>`) built
   via `build_component_pkg.{sh,cmd}` and registered in `pkg_receipt_registry.json`.
3. **`suite_orchestrator`**: Multi-component stack orchestrating shared runtimes and datastores via
   `pkg_chainer.{sh,cmd}` (or remote `<pkg-ref>` streaming in `Distribution.xml`).

```mermaid
flowchart TD
    DMG["Stack.dmg (UDZO + UDIF SLA + .app + Uninstall.command)"] --> PKG["Install Stack.pkg (XAR Product Archive)"]
    PKG --> DIST["Distribution.xml + ChoiceChangesXML"]
    PKG --> CHAIN["pkg_chainer.sh (Transaction Journal & Ref-Counter)"]
    CHAIN --> MYSQL["org.libscript.component.mysql (launchd)"]
    CHAIN --> REDIS["org.libscript.component.redis (launchd)"]
    CHAIN --> PY["org.libscript.component.python"]
    CHAIN --> SQL["sql_provisioner.sh (Logical Tenant DB & VHost)"]
```

---

## 2. Deterministic Receipt Registry & Reference Counting

Apple's native `pkgutil` receipt database (`/var/db/receipts/`) records flat package installations
globally, without native multi-tenant reference counting when two stacks depend on the same database
daemon. `synthesis/macos/pkg_chainer.{sh,cmd}` bridges `pkgutil` with deterministic reference files
under `/Library/Application Support/LibScript/`:

- **Receipt Registry (`pkg_receipt_registry.json`)**: Maps every modular component (`mysql`,
  `redis`, `mongodb`, `python`, `nodejs`, `meilisearch`, `caddy`, `gunicorn`, `exim`, `nodeenv`,
  `postgres`, `nginx`) to its deterministic `pkg_identifier` (`org.libscript.component.<name>`),
  `launchd_label` (`org.libscript.<name>`), `install_prefix` (`/Library/LibScript/<DirName>`),
  `data_dir` (`/Library/Application Support/LibScript/<DirName>/data`), and corresponding Windows
  MSI `UpgradeCode` (`msi_upgrade_code`).
- **Reference Count Lifecycle**:
  1. **Open edX Installed**: `receipts/mysql/openedx.ref` created -> `refcount = 1`.
  2. **WordPress Installed**: `pkg_chainer.sh` detects `PREEXISTING=1` MySQL (`pkgutil --pkg-info` /
     existing `.ref`), skips re-provisioning the daemon binary, writes
     `receipts/mysql/wordpress.ref` -> `refcount = 2`, and provisions logical `wordpress` schema via
     `sql_provisioner.sh`.
  3. **Open edX Uninstalled**: `sql_provisioner.sh --action deprovision` removes Open edX's tenant
     hook metadata, `openedx.ref` is deleted -> `refcount = 1`; `org.libscript.mysql` `launchd`
     daemon continues serving WordPress uninterrupted.
  4. **WordPress Uninstalled**: `wordpress.ref` is deleted -> `refcount = 0`; `pkg_chainer.sh`
     unloads `/Library/LaunchDaemons/org.libscript.mysql.plist`, runs `pkgutil --forget`, and
     preserves `/Library/Application Support/LibScript/MySQL/data` unless `--purge-data` was passed.

---

## 3. Transactional Rollback & Preexisting Daemon Protection

Every `pkg_chainer.sh --action install` session opens an append-only journal at
`/Library/Application Support/LibScript/transactions/<app_id>_<epoch>_<pid>.log`:

```text
TX_STEP|mysql|PREEXISTING=1|PKG=/Library/Caches/.../libscript-mysql-8.0-online.pkg
TX_STEP|caddy|PREEXISTING=0|PKG=/Library/Caches/.../libscript-caddy-2.8-online.pkg
```

If any downstream component or post-install hook fails:

1. `rollback_transaction` walks the journal in reverse (**LIFO**) order.
2. Newly installed components (`PREEXISTING=0`) whose remaining refcount is `0` are unloaded,
   removed, and forgotten from `pkgutil`.
3. Pre-existing components (`PREEXISTING=1`) have only the failed caller's `.ref` file removed —
   running services and existing tenants are never disrupted.

---

## 4. Logical Provisioning & Remote DBaaS Bypass (`sql_provisioner`)

`synthesis/macos/sql_provisioner.{sh,cmd}` decouples physical daemon installation from logical
application state:

- **`USER_DB_STRATEGY=local` (default)**: Invokes
  `_lib/databases/<engine>/hooks/provision_tenant.{sh,cmd}` and
  `engine/hooks/databases/provision_logical_db.{sh,cmd}` against the local shared daemon.
- **`USER_DB_STRATEGY=remote`**: `Distribution.xml` (`ls_should_install_local_db()`) automatically
  deselects local database `<choice>` packages while `sql_provisioner` provisions the target schema
  over the supplied `DB_URL` / remote host.
