# `Dockerfile` & `docker-compose.yml` Container Synthesis Guide

This guide documents LibScript's dual-topology `Dockerfile` and `docker-compose.yml` synthesis
architecture (`synthesis/docker/` and `synthesis/formats/{docker,dockerfile,docker_compose}.*`) —
the container counterpart to [WINDOWS_MSI.md](WINDOWS_MSI.md), [MACOS_PKG_DMG.md](MACOS_PKG_DMG.md),
and [LINUX_DEB_RPM_APK.md](LINUX_DEB_RPM_APK.md). For repo-wide `libscript` vs. `distro` variant
selection, single-runtime `FROM` optimization, and multi-stage `COPY --from=` libc guardrails, see
[CHOOSE_OFFICIAL_GUIDE.md](CHOOSE_OFFICIAL_GUIDE.md) and [TODO_PLAN.md](TODO_PLAN.md).

## Overview

LibScript synthesizes deterministic, layer-cached `Dockerfile` and `docker-compose.yml` stacks from
ad-hoc CLI component lists, `libscript.json` manifests, `packaging.json` specifications, or complex
multi-service workloads (such as Open edX) across Linux, macOS, BSD, illumos, and Windows hosts:

- **Optimal `ADD` Download Layer Caching (`--online`, default)**:
  - Resolves remote runtime, datastore, wheel, npm, and codebase archives across CLI URL overrides,
    `offline_bundle.linux.json`, `_lib/checksums.txt`, and `synthesis/docker/artifact_catalog.json`.
  - Emits `ADD <url> /opt/libscript_cache/<pkg>/<filename>` **strictly before** `COPY` layers so
    application or script edits never invalidate cached upstream downloads, aligns 1:1 with
    `libscript_download` lookup paths in `engine/common/pkg_mgr.{sh,cmd}`, and normalizes `0600`
    `ADD` permissions via `RUN chmod -R a+rX /opt/libscript_cache`.
  - Supports `--add-checksum` (`# syntax=docker/dockerfile:1` + `ADD --checksum=sha256:<digest>`)
    while automatically suppressing placeholder empty-byte hashes (`e3b0c442...`).
- **Official Upstream Image Reuse + Custom Service Dockerfiles**:
  - In `docker-compose.yml` mode (`--image-strategy=official-backing`, default), standard stateful
    backing services (`postgres`, `mysql`, `mariadb`, `redis`, `valkey`, `mongodb`, `meilisearch`,
    `rabbitmq`, `memcached`, `etcd`, `minio`, `openbao`) reuse their official upstream OCI images
    (e.g. `postgres:16-alpine`, `redis:7.2-alpine`) with persistent named volumes, DNS environment
    injection (`POSTGRES_HOST=postgres`, `DATABASE_URL=...`), and native healthchecks — emitting
    zero redundant `Dockerfile.postgres` files.
  - Non-daemon language runtimes (`python`, `nodejs`, `go`, `rust`, etc.) are automatically folded
    as `ADD`-cached layers into custom application `Dockerfile.<service>` images rather than
    spawning standalone containers that immediately exit.
  - Granular overrides (`--no-official-images` / `--all-custom`, `--image-strategy=official-all`,
    `--official-components=<csv>`, `--custom-components=<csv>`) allow hybrid per-component control.
- **Dual Container Topologies for Complex Workloads (e.g., Open edX)**:
  1. **Option (a) — Single Monolithic Mega-`Dockerfile` (`--monolithic` /
     `--topology=monolithic`)**: Packages all runtimes, datastores, web servers, and application
     roles into one self-contained `Dockerfile` supervised by
     `/usr/local/bin/libscript-mega-entrypoint.sh` with `INT`/`TERM` signal handling, first-boot
     initialization guards, `EXPOSE`, `VOLUME`, and `HEALTHCHECK`.
  2. **Option (b) — Coordinated Multi-`Dockerfile` + `docker-compose.yml` (`--compose` /
     `--topology=compose`)**: Reuses official upstream datastore images (`mysql`, `redis`, `mongo`,
     `getmeili/meilisearch`) alongside small role-specific `Dockerfile.openedx-lms`,
     `Dockerfile.openedx-cms`, `Dockerfile.openedx-workers`, `Dockerfile.openedx-beat`, and optional
     `Dockerfile.openedx-caddy` files sharing identical cached base layers.
- **Air-Gapped Offline Mode (`--offline`)**:
  - Enforces `LIBSCRIPT_OFFLINE="1"`, `LIBSCRIPT_FORCE_OFFLINE="1"`, `PIP_NO_INDEX="1"`,
    `PIP_FIND_LINKS="/opt/libscript_cache/wheels"`, `npm_config_offline="true"`,
    `COPY cache/ /opt/libscript_cache/`, `internal: true` isolated Compose networks, read-only cache
    volume mounts, and zero `ADD http*`, `curl`, `wget`, or `git clone` directives.

---

## CLI Usage Examples

### 1. Complex Workload (Open edX) — Mega-`Dockerfile` vs. Multi-`Dockerfile` Compose

```sh
# Option (a): Everything in one self-contained mega-Dockerfile
./libscript.sh package-as docker workloads/apps/openedx \
  --monolithic --online --add-checksum --out-dir dist/openedx-mega

# Option (b): Multiple small role Dockerfiles coordinated by docker-compose.yml
./libscript.sh package-as docker workloads/apps/openedx \
  --compose --online --with-caddy --out-dir dist/openedx-compose

# Air-gapped offline variants for both topologies
./libscript.sh package-as docker workloads/apps/openedx --monolithic --offline --out-dir dist/openedx-mega-offline
./libscript.sh package-as docker_compose workloads/apps/openedx --offline --out-dir dist/openedx-compose-offline
```

### 2. Hybrid Stack — Official `postgres` & `redis` + Custom Application & Proxy

```sh
# Reuses official postgres:16-alpine & redis:7.2-alpine; folds python 3.12 into Dockerfile.my_server_api
./libscript.sh package-as docker_compose \
  --out-dir dist/api-compose \
  redis 7.2 nginx 1.26 python 3.12 my_server_api 1.2.0 postgres 16

# Or from a declarative packaging.json stack manifest
./libscript.sh package-as docker --compose \
  --out-dir dist/api-pkg-compose \
  synthesis/linux/specs/my_server_api_stack.packaging.json

# Force a custom LibScript-built PostgreSQL Dockerfile while keeping Redis on official image
./libscript.sh package-as docker_compose \
  --custom-components=postgres --out-dir dist/api-custom-pg \
  redis 7.2 my_server_api 1.2.0 postgres 16
```

Equivalent Windows Batch commands run identically via `.\libscript.cmd package-as docker ...` and
`.\libscript.cmd package-as docker_compose ...`.

---

## Validation & Automated Test Suite

```sh
# Structural ADD-ordering, empty-SHA, official-reuse, DAG depends_on, and offline auditor
./devtools/audit/docker_validation.sh dist/openedx-mega/Dockerfile --mode online
./devtools/audit/docker_validation.sh dist/api-compose/docker-compose.yml \
  --mode online --expect-official postgres,redis --expect-custom my_server_api,nginx

# End-to-end automated test suites
./tests/test_package_as_docker_offline.sh
./tests/test_docker_add_caching.sh
./tests/test_docker_compose_official_reuse.sh
./tests/test_openedx_docker_modes.sh
```
