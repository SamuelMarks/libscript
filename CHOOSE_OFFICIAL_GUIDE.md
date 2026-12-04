# Official Base Image & Distribution-Maintained Variant Reuse Guide (`CHOOSE_OFFICIAL_GUIDE.md`)

LibScript gives operators, packagers, and developers deterministic control over whether any
component, category, stack, container, or operating system host provisions the **`libscript`
variant** (isolated, side-by-side versioned installations under `${LIBSCRIPT_HOME}`) or the
**`distro` variant** (canonical OS-package-manager-maintained packages and top official Docker Hub
OCI images) — with explicit version-satisfaction, fallback, receipt, and air-gapped offline
policies.

For the full engineering roadmap and checklist across `T0`–`T5`, see [TODO_PLAN.md](TODO_PLAN.md).

---

## 1. Decision Matrix: `libscript` vs. `distro` Variants

| Variant Identifier    | Shorthands & Aliases                                                                                      | Provenance & Runtime Layout                                                                                                                                                                                                                                                                                               | Best Suited For                                                                                                                                                                                    |
| :-------------------- | :-------------------------------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **`libscript`**       | `libscript-variant`, `libscript_native`, `custom`, `--prefer-libscript`                                   | Isolated side-by-side installation under `${LIBSCRIPT_HOME}/<comp>/<ver>` with `O(1)` `use` symlink/shim switching in `${LIBSCRIPT_HOME}/bin`.                                                                                                                                                                            | Developer laptops, multi-project CI runners, exact patch-version pinning, non-root userland environments, and custom `Dockerfile.<comp>` builds.                                                   |
| **`distro`**          | `distro-variant`, `distro-pkg`, `official`, `system`, `os-native`, `--prefer-distro`, `--choose-official` | Canonical OS-maintained packages (`apt-get`, `apk`, `dnf`, `pkg`, `brew`, `port`, `winget`, `choco`, `scoop`) and official Docker Hub Library images. **Zero unrequested third-party repositories or external GPG keys.**                                                                                                 | Hardened enterprise servers, OS-vendor security patch SLA compliance, ultra-light `.deb`/`.rpm`/`.apk`/`.pkg`/`.msi`/`.txz`/`.p5p` meta-packages, and single-runtime `FROM <official>` containers. |
| **`distro-backing`**  | `official-backing`                                                                                        | Hybrid policy: `distro` packages or official Docker Hub images for stateful backing datastores, caches, and brokers (`postgres`, `mysql`, `mariadb`, `redis`, `valkey`, `mongodb`, `meilisearch`, `rabbitmq`, `memcached`, `etcd`, `minio`, `openbao`) + isolated `libscript` builds for language runtimes & custom apps. | Production full-stack deployments and `docker-compose.yml` topologies (built-in Compose default).                                                                                                  |
| **`distro-runtimes`** | `official-runtimes`                                                                                       | Hybrid policy: `distro` packages / official runtime base images (`nodejs`, `python`, `go`, `rust`, `ruby`, `java`, `php`, `dotnet`) + isolated `libscript` / custom service configurations.                                                                                                                               | Polyglot application containers reusing official runtime base layers (`FROM python:3.12-slim-bookworm`, `FROM node:22-bookworm-slim`).                                                             |
| **`vendor-repo`**     | `upstream-repo`                                                                                           | Explicit opt-in upstream vendor OS repositories (`apt.postgresql.org` PGDG, `deb.nodesource.com`, `nginx.org`, `repo.mongodb.org`, `packages.microsoft.com`, Cloudsmith).                                                                                                                                                 | Hosts requiring newer upstream major releases via OS package managers while explicitly consenting to vendor signing keys.                                                                          |
| **`from-source`**     | `source`, `--from-source`                                                                                 | Local verified source tarball compilation via `engine/common/source_builder.{sh,cmd}` into `${LIBSCRIPT_HOME}`.                                                                                                                                                                                                           | Custom compiler flags (`--toolchain=clang`), hardened CFLAGS, or exotic CPU/OS targets.                                                                                                            |

---

## 2. Deterministic 8-Level Precedence Chain

`engine/common/variant_resolver.{sh,cmd}` evaluates variant provenance deterministically from
highest (1) to lowest (8) priority:

1. **Per-component CLI override**: `--distro-components=postgres,redis`,
   `--libscript-components=nodejs`, or `./libscript.sh install postgres 16 --variant=distro`
2. **Per-component environment variable**: `<COMP>_VARIANT` (e.g. `POSTGRES_VARIANT=distro`),
   harmonized with `<COMP>_INSTALL_METHOD` and `<COMP>_PKG_MGR`
3. **Per-dependency manifest field**: `deps.<comp>.variant` in `libscript.json` or
   `chained_packages[].variant` in `packaging.json`
4. **Global CLI flag**: `--variant=<mode>`, `--prefer-distro` / `--choose-official`, or
   `--prefer-libscript`
5. **Stack/profile manifest policy**: `variant_policy.distro_components`,
   `variant_policy.libscript_components`, `variant_policy.per_platform.<os>`, and
   `variant_policy.default_variant` in `libscript.json`, `packaging.json`, or
   `synthesis/profiles/*.json`
6. **Global environment variable**: `LIBSCRIPT_VARIANT` (harmonized with
   `LIBSCRIPT_DEFAULT_INSTALL_METHOD`)
7. **Persistent host/user preferences**:
   `${LIBSCRIPT_CONFIG_DIR:-~/.config/libscript}/preferences.json` (POSIX),
   `/etc/libscript/preferences.json` (system-wide), or `%APPDATA%\libscript\preferences.json`
   (Windows)
8. **Built-in non-breaking default**: `libscript` for standalone CLI version management (with
   automatic `musl`-native `apk` safety on Alpine when no `musl` prebuilt tarball exists);
   `distro-backing` (`official-backing`) for `docker-compose.yml`

---

## 3. CLI, Manifest, Persistent Config & REST API Usage

### CLI Examples (POSIX & Windows Batch)

```sh
# Install PostgreSQL 16 from the OS distribution's official archive (zero third-party GPG keys)
./libscript.sh install postgres 16 --prefer-distro

# Hybrid stack install: distro PostgreSQL & Redis + isolated LibScript Node.js 22
./libscript.sh install-deps --variant=distro-backing

# Enforce exact or major version satisfaction; fail with exit code 65 instead of falling back
./libscript.sh install nodejs 22 --variant=distro --version-policy=major --strict-variant
```

```cmd
:: Windows Batch: install official WinGet packages silently with 2x idempotency
.\libscript.cmd install postgres 16 --prefer-distro
.\libscript.cmd install nodejs 22 --variant=distro --pkg-mgr=winget
```

### Persistent User/Host Preferences & Provenance Inspection (`config variant`)

```sh
# Set global persistent preference and pin Node.js to isolated LibScript management
./libscript.sh config variant set distro-backing
./libscript.sh config variant pin nodejs libscript
./libscript.sh config variant get

# Inspect winning rule, OS package spec, Docker Hub tag, candidate version, and FHS paths
./libscript.sh config variant explain postgres 16
```

### Declarative `libscript.json` & `packaging.json` Policy

```json
{
  "name": "acme-platform",
  "version": "2.4.0",
  "variant_policy": {
    "default_variant": "distro-backing",
    "version_policy": "major",
    "fallback": "libscript",
    "allow_vendor_repos": false,
    "per_platform": {
      "debian": "distro-backing",
      "ubuntu": "distro-backing",
      "alpine": "distro",
      "rocky": "distro-backing",
      "omnios": "distro",
      "freebsd": "distro",
      "macos": "distro-backing",
      "windows": "distro-backing",
      "docker": "distro"
    }
  },
  "deps": {
    "nodejs": {
      "version": "22",
      "variant": "libscript"
    },
    "postgres": {
      "version": "16",
      "variant": "distro",
      "version_policy": "major"
    },
    "redis": {
      "version": "7.2",
      "variant": "distro"
    }
  }
}
```

### ISO C11 Programmatic REST API (`libscript-rest-api/`)

- `GET /v1/variants?component=postgres&version=16`: Returns JSON provenance resolution, target
  platform, `pkg_mgr`, native package spec, Docker Hub tag, and FHS paths.
- `POST /v1/package-as` and `POST /v1/synthesis` (`/api/v1/artifacts/generate`): Accept `variant`,
  `version_policy`, `strict_variant`, `distro_components`, and `libscript_components` per
  `libscript-rest-api/openapi.yaml` (OpenAPI 3.2.0).

---

## 4. Docker Hub Top Official Base Images & Multi-Stage Reuse (`synthesis/docker/`)

When synthesizing `Dockerfile` and `docker-compose.yml` artifacts
([DOCKER_COMPOSE_GUIDE.md](DOCKER_COMPOSE_GUIDE.md)):

- **Single-Runtime Official `FROM` Selection**: When an application service requires one primary
  runtime (`nodejs`, `python`, `go`, `rust`, `ruby`, `java`, `php`, `dotnet`, `bun`, `deno`) and
  official reuse is enabled (`--variant=distro` or `--variant=distro-runtimes`), LibScript emits
  `FROM node:22-bookworm-slim`, `FROM python:3.12-slim-bookworm`, or `FROM node:22-alpine` (matching
  `--base=debian|trixie|ubuntu|alpine|rocky`) and omits redundant runtime download/install layers.
- **Multi-Runtime `COPY --from=` vs. `distro-pkg` Layers**: For polyglot containers (e.g. Python +
  Node.js), `--docker-runtime-reuse=multistage` emits multi-stage
  `COPY --from=node:22-bookworm-slim` layers while verifying `glibc` vs. `musl` compatibility
  (preventing `alpine` `musl` binaries from ever being copied into `bookworm` `glibc` stages,
  validated by `devtools/audit/docker_validation.{sh,cmd}`), whereas
  `--docker-runtime-reuse=distro-pkg` installs secondary runtimes via `apt-get` / `apk` / `dnf`.
- **Backing Datastore & Ingress Official Images**: Supports `postgres`, `mysql`, `mariadb`, `redis`,
  `valkey`, `mongodb`, `meilisearch`, `rabbitmq`, `memcached`, `etcd`, `minio`, `openbao`,
  `clickhouse`, `opensearch`, `cassandra`, `cockroachdb`, `influxdb`, `couchdb`, `nats`, `nginx`,
  `caddy`, `httpd`, `traefik`, `haproxy`, and `envoy`, plus Windows Server Core / Nano Server base
  images when `--os=windows` is targeted.

---

## 5. Per-Platform Official Behavior Across All 7 Primary Target OSes

| Platform               | Package Manager(s)                   | Official Channels                                                                                                    | Representative FHS Paths (`env.{sh,cmd}`)                                                                                                                | Service Supervisor (`service.{sh,cmd}`)                                                               | Native Installer Synthesis (`package-as`)                                                                                          |
| :--------------------- | :----------------------------------- | :------------------------------------------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------- |
| **1. macOS**           | `brew` (default), `port`             | `homebrew-core` bottles, `macports`                                                                                  | `/opt/homebrew/opt/{node@22,postgresql@16}/bin`, `/usr/local/opt/...`, `/opt/local/bin`                                                                  | `launchd` (`brew services`, `~/Library/LaunchAgents`, `/Library/LaunchDaemons`), `port load`          | `.pkg` & `.dmg` emitting companion `Brewfile` and reusing Homebrew/MacPorts installs ([MACOS_PKG_DMG.md](MACOS_PKG_DMG.md))        |
| **2. Windows**         | `winget` (default), `choco`, `scoop` | `winget-pkgs` (`OpenJS.NodeJS.22`, `PostgreSQL.PostgreSQL.16`), Chocolatey, Scoop                                    | `C:\Program Files\nodejs`, `C:\Program Files\PostgreSQL\<ver>\bin`, `%LOCALAPPDATA%\Programs\Python\Python312`, `%USERPROFILE%\scoop\apps\<app>\current` | Windows SCM (`sc.exe`: `postgresql-x64-16`, `MySQL80`, `MariaDB`, `Redis`, `RabbitMQ`)                | `.msi` emitting `.configuration.dsc.yaml` WinGet DSC manifests & reusing WinGet runtimes ([WINDOWS_MSI.md](WINDOWS_MSI.md))        |
| **3. Alpine Linux**    | `apk`                                | `main`, `community` (`v3.20`, `v3.21`, `edge`)                                                                       | `/usr/bin`, `/usr/sbin`, `/var/lib/postgresql/<ver>/data`                                                                                                | `OpenRC` (`rc-service`, `rc-update`, `*-openrc` sub-packages)                                         | `.apk` emitting native `.PKGINFO` `depend =` entries without `libscript-<comp>.apk` ([LINUX_DEB_RPM_APK.md](LINUX_DEB_RPM_APK.md)) |
| **4. Debian & Ubuntu** | `apt-get` / `dpkg`                   | `packages.debian.org` (`bookworm`, `trixie`), `packages.ubuntu.com` (`jammy`, `noble` `main` + `universe`)           | `/usr/bin`, `/usr/lib/postgresql/<ver>/bin`, `/etc/postgresql/<ver>/main`                                                                                | `systemd` (`postgresql`, `redis-server`, `nginx`) + container `policy-rc.d` (`exit 101`)              | `.deb` emitting native `DEBIAN/control` `Depends:` clauses (including `valkey-server \| redis-server`)                             |
| **5. Rocky Linux**     | `dnf` / `rpm`                        | `baseos`, `appstream` (module streams `nodejs:22`, `postgresql:16`), `crb`, optional `epel` (`LIBSCRIPT_ALLOW_EPEL`) | `/usr/bin`, `/usr/pgsql-<ver>/bin`, `/var/lib/pgsql/data`                                                                                                | `systemd` (`postgresql`, `mysqld`, `mariadb`, `redis`, `valkey`, `nginx`, `httpd`) + SELinux booleans | `.rpm` populating Header `REQUIRES` (`TAG 1049`) with native Rocky capabilities                                                    |
| **6. OmniOS**          | `pkg` (`pkg-ips`), optional `pkgin`  | `pkg.omnios.org` `core` + `extra.omnios` (`ooce/*`) (`LIBSCRIPT_OMNIOS_EXTRA_PUBLISHER`)                             | `/opt/ooce/bin`, `/opt/ooce/sbin`, `/opt/ooce/node-22/bin`, `/opt/ooce/pgsql-16/bin`                                                                     | illumos SMF (`svcadm`, `svcs`: `svc:/ooce/database/postgresql-16:default`) + IPS `pkg set-mediator`   | `.p5p` (`package-as p5p` / `ips`) emitting `depend type=require fmri=pkg:/ooce/...`                                                |
| **7. FreeBSD**         | `pkg(8)` (`pkg-freebsd`)             | `pkg.freebsd.org` `quarterly` & `latest` (`14.x`, `15.x`)                                                            | `/usr/local/bin`, `/usr/local/sbin`, `/var/db/postgres/data<ver>`                                                                                        | BSD `rc.d` (`/etc/rc.conf.d/<svc>`, `sysrc`, `service(8)`) + `pkg -r <sysroot>`                       | `.pkg` / `.txz` emitting `+MANIFEST` `deps` origins + `Jailfile` / `ocijail` base layers                                           |

---

## 6. Installation Receipts & Pre-Existing Host Package Safeguards

Every installation records an idempotent JSON receipt at
`${LIBSCRIPT_DATA_DIR}/receipts/<component>/install_receipt.json` capturing:

- `"variant"`: `"distro"`, `"vendor-repo"`, `"libscript"`, or `"from-source"`
- `"pkg_mgr"`: Concrete package manager used (e.g. `"apt-get"`, `"brew"`, `"winget"`, `"pkg-ips"`)
- `"native_packages"`: Array of native package atoms installed
- `"service_unit"`: Native supervisor unit / FMRI / SCM service name
- `"preexisting"`: `true` if the host package was already installed prior to LibScript (preserved
  across repeated `2x` idempotent runs)

When `./libscript.sh uninstall <component>` is invoked and `"preexisting": true`, LibScript unlinks
only its own shims/receipts and **never** uninstalls pre-existing system packages from the host.

---

## 7. Air-Gapped Offline Hydration (`--offline --variant=distro`)

`./libscript.sh hydrate-cache --variant=distro` prefetches and pins native distribution closures and
official OCI images into deterministic local caches so `LIBSCRIPT_FORCE_OFFLINE=1` installs with
zero network socket attempts:

- **Docker Hub OCI Images**: `cache/oci/<component>_<tag>.tar` (`skopeo copy` / `docker save` +
  `pull_policy: never`)
- **Debian / Ubuntu**: `cache/apt/*.deb` + local `Packages.gz` index
  (`synthesis/repogen/deb_index.*`)
- **Alpine**: `cache/apk/*.apk` + `APKINDEX.tar.gz` (`synthesis/repogen/apk_index.*`)
- **Rocky Linux**: `cache/dnf/*.rpm` + `repodata/` (`synthesis/repogen/rpm_index.*`)
- **FreeBSD**: `cache/freebsd-pkg/*.pkg` + `pkg repo`
- **OmniOS**: `cache/omnios/repo.p5p` (`pkgrecv -a`)
- **macOS**: `cache/brew/` bottles (`brew fetch --deps`)
- **Windows**: `cache\winget\` installers + YAML manifests (`winget download --exact --id`)
