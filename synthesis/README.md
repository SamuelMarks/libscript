# Tier 3 (`T3`): Image, OS & Artifact Synthesis (`synthesis/`)

## Overview

`synthesis/` compiles atomic `T1`/`T2` recipes (`_lib/`) and offline `Plane A` traits (`traits/`)
into immutable OS images, unikernels, MCU firmware, and native installers:

- `synthesis/profiles/`: Declarative OS, unikernel, RTOS, hypervisor, and cloud profiles grouped by
  target family (`linux/`, `lfs/`, `freebsd/`, `illumos/`, `reactos/`, `unikernel/`, `rtos/`,
  `cloud/`, `hypervisor/`, `containers/`).
- `synthesis/schemas/`: `synthesis/schemas/os-config.schema.json` and `execution-plan*.schema.json`.
- `synthesis/vfs/` & `synthesis/disk/`: Target sysroot FHS staging, VFS/chroot runners, disk
  discovery, partitioning, LUKS encryption, and filesystem formatting.
- `synthesis/distro/` & `synthesis/repogen/`: Linux, FreeBSD, illumos, ReactOS, unikernel, RTOS, and
  Bento distro assemblers plus native package repository generators.
- `synthesis/formats/`, `synthesis/msi/`, `synthesis/macos/`, `synthesis/linux/` &
  `synthesis/docker/`: Unified `package-as` format drivers (`.msi`, `.deb`, `.rpm`, `.apk`, `.txz`,
  `.dmg`, `.pkg`, `docker`, `docker_compose`, `inno`, `nsis`, `qcow2`, `iso`, `raw_img`,
  `oci_image`, `unikernel_img`, `firmware_bin`), Modular Windows MSI synthesis (`synthesis/msi/`),
  Modular macOS `.pkg`/`.dmg` synthesis (`synthesis/macos/`, see
  [../MACOS_PKG_DMG.md](../MACOS_PKG_DMG.md)), Linux binary package synthesis (`synthesis/linux/`,
  see [../LINUX_DEB_RPM_APK.md](../LINUX_DEB_RPM_APK.md)), and Dual-Topology `Dockerfile` /
  `docker-compose.yml` synthesis (`synthesis/docker/`, see
  [../DOCKER_COMPOSE_GUIDE.md](../DOCKER_COMPOSE_GUIDE.md)).
