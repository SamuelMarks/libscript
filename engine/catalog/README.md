# LibScript Official Variant Catalog (`engine/catalog/`)

This Tier 0 (`T0`) directory stores the canonical, declarative catalog of official upstream Docker
Hub base/service images and distribution-package-manager-maintained OS packages
(`official_variants.json`), validated by `engine/schemas/official_variants.schema.json`.

## Contents

- `official_variants.json`: Unified cross-platform registry mapping canonical LibScript components
  (`nodejs`, `python`, `go`, `rust`, `postgres`, `mysql`, `mariadb`, `redis`, `valkey`, `nginx`,
  `caddy`, etc.) to:
  - Official Docker Hub images, multi-distro tag templates (`bookworm`, `trixie`, `noble`, `alpine`,
    `rocky`), multi-stage `COPY --from=` paths, and container healthchecks.
  - Native OS package names, versioned package templates, DNF module streams, IPS mediators, FHS
    paths, and init/service unit identifiers across **macOS** (`brew`, `port`), **Windows**
    (`winget`, `choco`, `scoop`), **Alpine Linux** (`apk`), **Debian Linux** (`apt-get`), **Ubuntu
    Linux** (`apt-get`), **Rocky Linux** (`dnf`), **OmniOS** (`pkg-ips`, `pkgin`), and **FreeBSD**
    (`pkg-freebsd`).
