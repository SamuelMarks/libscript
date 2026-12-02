# Modular Linux Package Chaining & Reference-Counted Daemon Architecture

This document specifies the modular Linux package identity registry, multi-tenant service reuse,
LIFO rollback journal, and non-destructive uninstallation semantics implemented in
`synthesis/linux/`.

## 1. Cross-Platform Component Identity Registry

`synthesis/linux/linux_receipt_registry.json` (validated by
`synthesis/linux/linux_receipt_registry.schema.json`) maps canonical `_lib/` components (`postgres`,
`mysql`, `mariadb`, `mongodb`, `redis`, `valkey`, `rabbitmq`, `nginx`, `caddy`, `python`, `nodejs`,
`git`) to deterministic Linux package names (`libscript-<comp>`), virtual capability `Provides`
tokens, `systemd` (`*.service`) and Alpine `OpenRC` (`/etc/init.d/*`) unit names, default ports, and
data directories while cross-linking 1:1 with:

- `synthesis/msi/guid_registry.json` (`msi_upgrade_code`)
- `synthesis/macos/pkg_receipt_registry.json` (`macos_pkg_id`)

## 2. Reference-Counted Multi-Tenant Sharing (`pkg_chainer`)

When multiple applications (for example `openedx` and `my-server-api`) share `libscript-postgres`,
`libscript-redis`, and `libscript-nginx` on the same Linux host:

1. **Install / Upgrade (`register` & `execute-chain`)**:
   - Inspects whether the target service unit or TCP listener is already active (`PREEXISTING=1`).
   - Records `/var/lib/libscript/receipts/<comp>/<app_id>.ref` (`REFCOUNT` increments `1 -> 2`).
   - Appends each step (`INDEX|COMPONENT|VERSION|PREEXISTING|NEW_REF`) to an atomic transaction
     journal.
2. **Mid-Chain Failure Rollback (`rollback`)**:
   - Walks the journal in strict Last-In-First-Out (LIFO) reverse order.
   - Removes newly written `.ref` files when `NEW_REF=1`, and stops/uninstalls ONLY components that
     were freshly provisioned (`PREEXISTING=0`) and now have `REFCOUNT == 0`, guaranteeing zero
     disruption to pre-existing production tenants.
3. **Safe Uninstallation vs Purging (`unregister`)**:
   - Decrements `/var/lib/libscript/receipts/<comp>/<app_id>.ref`.
   - If `REFCOUNT > 0`, leaves the shared daemon running untouched.
   - If `REFCOUNT == 0`, stops and disables the service unit while **strictly preserving**
     `/var/lib/libscript/<comp>/data`.
   - Data directories are removed only on `dpkg --purge` / `apt purge` or explicit `--purge-data`.
