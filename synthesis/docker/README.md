# Tier 3 (`T3`) Container & Compose Synthesis (`synthesis/docker/`)

## Overview

`synthesis/docker/` implements LibScript's dual-topology `Dockerfile` and `docker-compose.yml`
container synthesis engine across POSIX (`/bin/sh`) and Windows Batch (`.cmd`), matching the
architectural depth of `synthesis/msi/`, `synthesis/macos/`, and `synthesis/linux/`.

## Modules & Catalogs

- `_docker_common.{sh,cmd}` & `normalize_spec.jq`: Normalizes CLI `<pkg> [ver] [url]` triples,
  `libscript.json`, `*.packaging.json`, and workload directories (`workloads/apps/*`) into a
  canonical `spec.json` with capability classification (`backing_service`, `proxy_service`,
  `language_runtime`, `custom_daemon`), 5-tier `ADD` download-cache resolution, and atomic
  compare-and-replace idempotent writers.
- `build_dockerfile.{sh,cmd}` & `render_dockerfile.jq`: Synthesizes **Option (a) — Single Monolithic
  / Mega-`Dockerfile`** artifacts with `ADD` download-caching directives strictly preceding `COPY`,
  `RUN chmod -R a+rX /opt/libscript_cache` non-root readability, BuildKit `--add-checksum` digest
  pinning, air-gapped `--offline` support, and multi-daemon
  `/usr/local/bin/libscript-mega-entrypoint.sh` supervision.
- `build_compose.{sh,cmd}` & `render_compose.jq`: Synthesizes **Option (b) — Coordinated
  `docker-compose.yml` + Multiple Small `Dockerfile.<service>`** suites reusing official upstream
  OCI images (`postgres`, `mysql`, `mariadb`, `redis`, `valkey`, `mongodb`, `meilisearch`,
  `rabbitmq`, `memcached`), folding non-daemon language runtimes into custom application containers,
  and wiring cycle-free DAG `depends_on` healthchecks.
- `official_images.{json,schema.json}`: Registry of canonical upstream OCI images, tag templates,
  volumes, environment mappings, and online/offline healthchecks.
- `artifact_catalog.{json,schema.json}`: Deterministic Linux `x64`/`arm64` upstream archive URLs and
  SHA-256 digests complementing `_lib/checksums.txt` and `offline_bundle.linux.json`.

See [../../DOCKER_COMPOSE_GUIDE.md](../../DOCKER_COMPOSE_GUIDE.md) for end-to-end usage examples.
