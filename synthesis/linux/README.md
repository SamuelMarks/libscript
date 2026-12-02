# Linux Native & Cross-OS Installer Synthesis (`synthesis/linux/`)

`synthesis/linux/` is LibScript's Tier 3 (`T3`) packaging subsystem for Debian (`.deb`), Red Hat /
Rocky / Fedora (`.rpm`), and Alpine Linux (`.apk`) binary installers, modular component packages,
4-way air-gapped offline splits, and `<app>-meta` orchestrator meta-packages.

## Key Entrypoints

| Script                                    | Purpose                                                                                      |
| :---------------------------------------- | :------------------------------------------------------------------------------------------- |
| `ensure_packers.{sh,cmd}`                 | Compiles & caches ISO C11 `ls-deb-pack`, `ls-rpm-pack`, and `ls-apk-pack` binaries           |
| `_pack_archive.{sh,cmd}`                  | Low-level `.deb`, RPM v4 `.rpm`, and multi-stream APKv2 `.apk` binary assembler              |
| `build_component_linux_pkg.{sh,cmd}`      | Standalone reusable `libscript-<comp>` component builder (`--online`, `--offline`, `all`)    |
| `build_deb.{sh,cmd}`                      | Full-stack, multi-package, remote-repo, and 4-way offline `.deb` + `<app>-meta` builder      |
| `build_rpm.{sh,cmd}`                      | Full-stack, multi-package, remote-repo, and 4-way offline `.rpm` + `<app>-meta` builder      |
| `build_apk.{sh,cmd}`                      | Full-stack, multi-package, remote-repo, and 4-way offline `.apk` + `<app>-meta` builder      |
| `build.{sh,cmd}`                          | Multi-format batch orchestrator (`--format deb\|rpm\|apk\|all`)                              |
| `create_installer_from_json.{sh,cmd}`     | JSON-driven wrapper dispatching `packaging.json` manifests                                   |
| `hydrate_offline_cache.{sh,cmd}`          | Hydrates and SHA-256 verifies Linux `x64`/`arm64`/`musl` offline bundles                     |
| `verify_offline_linux.{sh,cmd}`           | Enforces the 5-point Enterprise Air-Gapped Checklist on offline `.deb`/`.rpm`/`.apk` suites  |
| `pkg_chainer.{sh,cmd}`                    | Reference-counted multi-tenant component installer & LIFO rollback journal                   |
| `sql_provisioner.{sh,cmd}`                | Idempotent PostgreSQL / MySQL / MariaDB role & database provisioner (`.pgpass` / `0600` cnf) |
| `detect_runtimes.{sh,cmd}`                | ELF `DT_NEEDED` (`glibc` vs `musl`), shebang, and stack dependency mapper                    |
| `synthesize_branding.{sh,cmd}`            | Generates DEP-5 `copyright`, consolidated EULA, `.desktop` launchers, and SVG/PNG icons      |
| `template_linux_pkg.{sh,cmd}`             | Generates Debconf `config`/`templates`, preseed, init units (`systemd`/`OpenRC`), and hooks  |
| `compare_cross_native_linux_pkg.{sh,cmd}` | Cross-OS vs native binary structural parity verifier                                         |

See [LINUX_DEB_RPM_APK.md](../../LINUX_DEB_RPM_APK.md) and
[ARCHITECTURE_MODULAR_LINUX_PKG.md](ARCHITECTURE_MODULAR_LINUX_PKG.md) for full usage details.
