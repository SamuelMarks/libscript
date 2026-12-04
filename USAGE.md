# Usage Guide

LibScript provides a unified, cross-platform interface for software provisioning, toolchain version
management, operating system synthesis, and multicloud AI cluster orchestration. All commands
maintain strict functional parity across `./libscript.sh` (POSIX `/bin/sh`) and `libscript.cmd`
(Windows Batch).

---

## 1. Native Toolchain Version Management (`T1`)

LibScript natively replaces external version managers like `nvm`, `fnm`, `volta`, `pyenv`, `uv`,
`rustup`, `rvm`, and `sdkman`. It provides universal capability-typed lifecycle operations across
all `498` atomic `T1`/`T2` recipes and `T3`–`T5` synthesis, infrastructure, and workload subsystems.

### The Universal Lifecycle Verbs

```sh
# 1. Query available versions from official upstream sources
./libscript.sh ls-remote nodejs
./libscript.sh ls-remote python
./libscript.sh ls-remote rust
./libscript.sh ls-remote postgres

# 2. Install specific versions side-by-side into ~/.libscript/<tool>/<version>/
./libscript.sh install nodejs 22.14.0
./libscript.sh install python 3.13t
./libscript.sh install rust 1.85.0
./libscript.sh install postgres 16.2

# 3. List locally installed versions
./libscript.sh ls nodejs
./libscript.sh ls python

# 4. Activate a version via O(1) ~/.libscript/bin symlinks or resolve workspace pin files
./libscript.sh use nodejs 22.14.0
./libscript.sh use python 3.13t
./libscript.sh resolve-env --format=sh

# 5. Manage cross-compilation targets and toolchain components (Rust, etc.)
./libscript.sh target-add rust wasm32-unknown-unknown
./libscript.sh component-add rust clippy

# 6. Cleanly uninstall a version (pruning orphaned ~/.libscript/bin symlinks)
./libscript.sh uninstall nodejs 20.0.0
```

### Direct Component CLI Execution

Every component in `_lib/` is an autonomous package manager and can be invoked directly:

```sh
# POSIX
./_lib/languages/nodejs/cli.sh ls-remote
./_lib/languages/python/cli.sh install 3.12
./_lib/languages/python/cli.sh use 3.12
./_lib/databases/postgres/cli.sh install 16
./_lib/databases/postgres/cli.sh start

# Windows Batch
_lib\languages\python\cli.cmd install 3.12
_lib\databases\postgres\cli.cmd start
```

### Installation Method Resolution Chain & Generic 3-Mode Build Substrate

When requesting a component, LibScript supports three universal installation and source-compilation
modes in addition to version manager fallbacks (see
[CHOOSE_OFFICIAL_GUIDE.md](CHOOSE_OFFICIAL_GUIDE.md) and [TODO_PLAN.md](TODO_PLAN.md) for full
`--variant=libscript|distro|distro-backing|distro-runtimes|vendor-repo|from-source` precedence,
`config variant explain`, and 7-OS FHS/service behavior):

1. **`libscript_native`** (Default: isolated binary download or compilation into
   `${LIBSCRIPT_HOME}`)
2. **`from-source`** (Compiles from verified source archive using `--toolchain=default` or a custom
   C/C++ toolchain: `gcc`, `clang`, `tcc`, `edgcpp`, `custom-cc`, or `--custom-cc=/path/to/cc`)
3. **`system` / `--pkg-mgr=<pm>`** (Explicitly targets any OS or ecosystem package manager:
   `apt-get`, `apk`, `dnf`, `brew`, `winget`, `choco`, `scoop`, `nix`, `spack`, `vcpkg`, `pkgx`,
   auto-bootstrapping `_lib/package-managers/<pm>` if not yet installed)
4. **`mise` / `asdf` / `pkgx` / `vfox`** (Third-party version manager delegation)

Override globally or per component via CLI flags or environment variables:

```sh
# Mode 1: Install via a specific package manager
./libscript.sh install sqlite latest --pkg-mgr=brew
./libscript.sh install sqlite latest --pkg-mgr=apt-get

# Mode 2: Build from source with the default platform C toolchain
./libscript.sh install sqlite 3.46.1 --from-source --toolchain=default

# Mode 3: Build from source with a custom C/C++ toolchain (gcc, clang, tcc, edgcpp, custom-cc)
./libscript.sh install sqlite 3.46.1 --from-source --toolchain=edgcpp
./libscript.sh install sqlite 3.46.1 --from-source --toolchain=custom-cc
./libscript.sh install sqlite 3.46.1 --custom-cc=/path/to/my-c-compiler

# Run multi-compiler differential C/C++ verification (SQLite amalgamation, Linux kernel & 13-target corpus)
./_lib/databases/sqlite/compare_compilers.sh
./_lib/kernel/linux/compare_compilers.sh
./tests/test_edgcpp_corpus_matrix.sh
```

### Inspecting Component & Workspace Environment (`info`, `env` & `resolve-env`)

```sh
# View installation paths, status, and ports
./libscript.sh info postgres 16

# Export environment variables in standard formats (json, docker, cmd, powershell)
FORMAT=json ./libscript.sh env postgres 16

# Resolve workspace pins (.libscript-version, .nvmrc, .python-version, rust-toolchain.toml) without eval
./libscript.sh resolve-env --dir=. --format=json
```

### Scaffolding New Component-Package-Managers (`scaffold` / `new-component`)

Create a new `T1` or `T2` component-package-manager directory under `_lib/<category>/<component>/`
with capability-typed POSIX `.sh`, Windows `.cmd`, schema, and documentation files
(`service.{sh,cmd}` generated strictly when `service-daemon` is included in `--capabilities`):

```sh
# 1. Interactive prompter wizard (optionally exporting answers to a reusable JSON spec)
./libscript.sh scaffold --interactive --export-json=my-tool.scaffold.json
libscript.cmd scaffold --interactive --export-json=my-tool.scaffold.json

# 2. Non-interactive generation from a JSON spec (conforming to component-scaffold.schema.json)
./libscript.sh scaffold --from-json=my-tool.scaffold.json
libscript.cmd scaffold --from-json=my-tool.scaffold.json

# 3. Non-interactive one-liner via CLI flags
./libscript.sh scaffold \
  --non-interactive \
  --name=zoxide \
  --category=utilities \
  --capabilities=userland-package \
  --description="A smarter cd command inspired by z and autojump." \
  --github-repo=ajeetdsouza/zoxide \
  --version-scheme=github-release \
  --os=all
```

---

## 2. Declarative OS Configuration & TUI Engine (`T3`)

LibScript can synthesize customized, bootable operating system images from declarative
specifications conforming to `synthesis/schemas/os-config.schema.json`.

### Interactive Terminal Configurator (`libscript config os`)

Launch an interactive terminal menu (matching Linux kernel `menuconfig` via ANSI VT100 / whiptail /
dialog):

```sh
# POSIX
./libscript.sh config os

# Windows Batch
libscript.cmd config os
```

### Working with Curated Profiles

Pre-configured profiles are available in `synthesis/profiles/`:

```sh
# Load a curated profile in the configurator
./libscript.sh config os --profile=linux-desktop-sway-wayland

# Validate an existing configuration against synthesis/schemas/os-config.schema.json
./libscript.sh config os --validate=my-os.json

# Export the active configuration to a portable JSON file
./libscript.sh config os --profile=linux-standard-server-glibc --export=server.json
```

Available curated profiles include:

- **Minimal & Enterprise Servers (`synthesis/profiles/{linux,freebsd}/`)**:
  `linux-minimal-headless-musl.json`, `linux-standard-server-glibc.json`,
  `freebsd-server-standard.json`
- **Modern Desktops & Compositors (`synthesis/profiles/{linux,freebsd}/`)**:
  `linux-desktop-sway-wayland.json`, `linux-desktop-hyprland.json`, `linux-desktop-kde-plasma.json`,
  `linux-desktop-xfce-x11.json`, `freebsd-desktop-xfce.json`
- **Linux From Scratch (LFS) Workstations (`synthesis/profiles/lfs/`)**:
  `lfs-minimal-headless.json`, `lfs-openrc-wayland-sway.json`, `lfs-runit-wayland-hyprland.json`,
  `lfs-s6-wayland-labwc.json`, `lfs-systemd-wayland-plasma6.json`, `lfs-systemd-wayland-gnome.json`,
  `lfs-sysvinit-x11-openbox.json`, `lfs-dinit-musl-minimal.json`
- **Distribution-Style Stacks (`synthesis/profiles/linux/`)**: `linux-alpine-style-minimal.json`,
  `linux-alpine-style-standard.json`, `linux-debian-style-minimal.json`,
  `linux-debian-style-server.json`, `linux-redhat-style-minimal.json`,
  `linux-redhat-style-server.json`
- **illumos & SunOS Syntheses (`synthesis/profiles/illumos/`)**: `minimal-server.json`,
  `cde-retro-x11.json`, `desktop-mate-x11.json`, `desktop-xfce-x11.json`, `hardened-runit.json`,
  `pkgsrc-developer.json`, `zfs-cloud.json`
- **ReactOS Win32 NT Syntheses (`synthesis/profiles/reactos/`)**: `minimal-headless-i686.json`,
  `desktop-classic-i686.json`, `developer-win32-i686.json`, `btrfs-appliance-i686.json`,
  `nightly-x86_64.json`
- **FreeDOS & MIT MS-DOS Syntheses (`synthesis/profiles/dos/`)**: `freedos-1.4-djgpp-i586.json`,
  `msdos-4.0-djgpp-i586.json`, `msdos-2.0-realmode-i8086.json`, `msdos-1.25-heritage-i8086.json`
- **Cloud, MicroVM & Open edX Unikernel Constellation Appliances
  (`synthesis/profiles/{cloud,hypervisor,unikernel}/`)**: `cloud-aws-ami-base.json`,
  `cloud-azure-vhd-base.json`, `cloud-gcp-gce-base.json`, `hypervisor-vmware-esxi.json`,
  `hypervisor-proxmox-template.json`, `firecracker-microvm-appliance.json`,
  `unikraft-nginx-redis.json`, `osv-cloud-runtime.json`, and the 8-profile
  `synthesis/profiles/unikernel/openedx/{lms-nanos,cms-nanos,celery-nanos,caddy-mfe-unikraft,mysql-osv,ferretdb-osv,valkey-unikraft,meilisearch-osv}.json`
  suite
- **RTOS & Embedded Microcontroller Profiles (`synthesis/profiles/rtos/`)**:
  `zephyr-qemu-x86_64-minimal.json`, `zephyr-cortex-m3-mcuboot-signed.json`,
  `zephyr-riscv64-mqtt-sqlite.json`, `zephyr-wamr-edge-appliance.json`,
  `freertos-cortex-m3-mps2-minimal.json`, `freertos-mqtt-littlefs-sensor.json`,
  `freertos-native-sim-ci.json`
- **Multi-Compiler Linux Kernel Profiles**: `linux-kernel-gcc-tiny.json`,
  `linux-kernel-clang-tiny.json`, `linux-kernel-tcc-tiny.json`, `linux-kernel-edgcpp-tiny.json`,
  `linux-kernel-custom-cc-tiny.json`, `linux-kernel-gcc-defconfig.json`,
  `linux-kernel-edgcpp-defconfig.json`, `linux-kernel-custom-cc-defconfig.json`

---

## 3. Universal Artifact Packaging (`package-as`)

The `package-as` engine transforms your local stack, container root, or synthesized OS configuration
into deployable media:

### Operating System & Virtualization Formats

```sh
# 1. Raw flashable disk image for bare-metal drives (dd if=... of=/dev/sdX)
./libscript.sh package-as raw-img

# 2. Virtual machine and hypervisor disk images (compressed)
./libscript.sh package-as qcow2            # QEMU / KVM / Proxmox VE
./libscript.sh package-as vmdk             # VMware ESXi / Workstation
./libscript.sh package-as vdi              # VirtualBox
./libscript.sh package-as vagrant-box       # Vagrant .box archive (QEMU / Libvirt / VirtualBox)
./libscript.sh package-as hyperv-vhd       # Microsoft Hyper-V (VHD/VHDX)
./libscript.sh package-as proxmox-template # Proxmox VE template

# 3. Direct cloud image synthesis
./libscript.sh package-as aws-ami          # Amazon AWS AMI
./libscript.sh package-as azure-vhd        # Microsoft Azure VHD
./libscript.sh package-as gcp-image        # Google Cloud Platform image

# 4. Hybrid live bootable ISO (UEFI + BIOS) with SquashFS and OverlayFS
./libscript.sh package-as iso

# 5. Bootable FreeBSD, illumos, ReactOS, and FreeDOS / MIT MS-DOS distribution images
./libscript.sh package-as bsd-img          # FreeBSD UFS/ZFS disk image (or freebsd-distro)
./libscript.sh package-as illumos-distro   # illumos / SunOS ZFS root pool image
./libscript.sh package-as reactos-distro   # ReactOS i686 / x86_64 image (--format iso|raw|qcow2|vhd|vmdk|box)
./libscript.sh package-as dos-distro       # FreeDOS 1.3/1.4 & MIT MS-DOS 1.25/2.0/4.00 image (or msdos-distro / dos-floppy)

# 6. Unikernel images (direct ELF for Firecracker/QEMU or UEFI/GPT & Azure VHD cloud-boot disks)
./libscript.sh package-as unikernel
./libscript.sh package-as unikernel --cloud-boot=uefi-gpt
./libscript.sh package-as unikernel --cloud-boot=azure-vhd

# 7. Signed MCUboot Zephyr / FreeRTOS microcontroller firmware (rtos-distro, firmware-bin, firmware-elf, firmware-hex, firmware-uf2, mcuboot-signed)
./libscript.sh package-as rtos-distro --format firmware-bin
./libscript.sh package-as mcuboot-signed

# 8. Clean rootfs archives for OCI containers, LXC, or FreeBSD Jails
./libscript.sh package-as rootfs-tar
./libscript.sh package-as docker
```

### Native Application Installers

```sh
# Windows Installers
./libscript.sh package-as msi              # Windows Installer (WiX / msi-rs)
./libscript.sh package-as innosetup        # Inno Setup (.exe)
./libscript.sh package-as nsis             # NSIS (.exe)

# macOS Packages
./libscript.sh package-as pkg              # Flat installer package
./libscript.sh package-as dmg              # Disk image

# Linux & BSD Packages
./libscript.sh package-as deb              # Debian / Ubuntu
./libscript.sh package-as rpm              # Fedora / RHEL / CentOS
./libscript.sh package-as apk              # Alpine Linux
./libscript.sh package-as txz              # FreeBSD package tarball

# Interactive Terminal Installer
./libscript.sh package-as tui
```

---

## 4. Universal Live-CD / Live-USB Multiboot Installer

LibScript provides an automated engine for building turn-key live bootable installer ISOs powered by
`msi-rs`:

```sh
# 1. Build a live hybrid installer ISO (--target linux|freebsd|illumos|reactos|all, --mode all|headless|tui|gui)
./devtools/build_live_installer.sh --target linux --mode all --output build/live-installer.iso
# Windows Batch:
devtools\build_live_installer.cmd --target linux --mode all --output build\live-installer.iso

# 2. Write the bootable installer image directly to physical USB media
./devtools/write_usb.sh build/live-installer.iso /dev/sdX

# 3. Capture automated visual verification screenshots across installer stages
./devtools/capture_msi_live_screenshots.sh --all
```

For mode options (Headless, TUI, kiosk GUI) and multi-OS co-installation details, consult
[LIVE_INSTALLER_GUIDE.md](LIVE_INSTALLER_GUIDE.md).

---

## 5. Declarative Stacks & Ingress (`libscript.json`)

Define multi-tier services, databases, and ingress in a `libscript.json` file:

```json
{
  "name": "enterprise-app",
  "domain": "app.example.com",
  "dependencies": {
    "toolchains": [{ "name": "python", "version": "3.12" }],
    "databases": [{ "name": "postgres", "version": "16" }],
    "servers": [{ "name": "nginx", "ports": [80, 443] }]
  },
  "services": [
    {
      "name": "backend",
      "command": "uvicorn main:app --port 8000",
      "env": { "PORT": "8000" }
    }
  ],
  "ingress": {
    "tls": "letsencrypt",
    "routes": [
      { "path": "/api/", "proxy_pass": "http://127.0.0.1:8000/" },
      { "path": "/", "root": "./web/dist", "try_files": "$uri $uri/ /index.html" }
    ]
  }
}
```

### Lifecycle Execution

```sh
# Resolve dependencies across tiers and stage components
./libscript.sh install-deps

# Daemonize services (systemd/launchd), configure netctl reverse proxy, and start daemons
./libscript.sh start

# Check running daemon status
./libscript.sh status all

# Stop all background services
./libscript.sh stop all
```

---

## 6. Multicloud & AI Cluster Deployment (`T4`)

Deploy stacks and custom synthesized OS images across public clouds, hypervisors, and AI hardware.

### High-Level Provisioning & Teardown

```sh
# Provision a stack on AWS: <provider> <node_name> <vpc/network> <region> <local_path> <remote_path>
./libscript.sh provision aws prod-node vpc-main us-east-1 ./ ~/app

# Provision on Azure
./libscript.sh provision azure prod-node rg-east eastus ./ ~/app

# Provision on GCP
./libscript.sh provision gcp prod-node project-main us-central1-a ./ ~/app

# Clean teardown of provisioned compute, NICs, and firewalls
./libscript.sh deprovision aws prod-node vpc-main us-east-1
```

### Multicloud Marketplace Publishing (`publish-marketplace`)

Stage UEFI/GPT & Hyper-V Gen2 VHD unikernel constellations, audit compliance (EULA, zero leaked
secrets, no public admin/datastore ports, SPDX 2.3 SBOM), and emit AWS Marketplace Catalog
`StartChangeSet` payloads, Azure Managed Application ARM packages, and GCP Producer Portal Terraform
Blueprints (`infrastructure/marketplace/marketplace-offer.schema.json`):

```sh
# Stage and validate the 8-appliance Open edX unikernel marketplace offer across AWS, Azure, and GCP
./libscript.sh publish-marketplace workloads/constellations/openedx-unikernel-pod/marketplace/offer.json --clouds=aws,azure,gcp --stage-only

# Windows Batch equivalent
libscript.cmd publish-marketplace workloads\constellations\openedx-unikernel-pod\marketplace\offer.json --clouds=aws,azure,gcp --stage-only
```

### Hardware-Accelerated AI & TPU Workloads

```sh
# Provision a Google Cloud TPU VM or GPU VM with GCS FUSE and TensorBoard telemetry
./infrastructure/providers/gcp-tpu-vm/cli.sh create my-tpu --accelerator-type=v4-8 --zone=us-central2-b
./infrastructure/providers/gcp-gpu-vm/cli.sh create my-gpu --gpu-type=nvidia-tesla-t4 --zone=us-central1-a

# Launch distributed training or serving across TPU Pod slices via GKE/XPK or direct TPU VM lockstep
./libscript.sh payload submit workloads/payloads/ai/gke-xpk-training/payload.json --scheduler xpk
./libscript.sh payload submit workloads/payloads/ai/gcp-tpu-vm/payload.json --scheduler tpu_vm
./libscript.sh payload submit workloads/payloads/ai/gke-xpk-inference/payload.json --scheduler xpk
./libscript.sh payload submit workloads/payloads/ai/vllm/payload.json --scheduler kubernetes
```

### Reverse Proxy & Ingress Management (`netctl`)

Use the `netctl` routing abstraction to emit configurations directly:

```sh
# Emit an Nginx reverse proxy configuration with upstream SSL termination
./libscript.sh netctl --listen 80 --listen 443 --proxy /api http://localhost:8000 --static / /var/www --emit nginx

# Emit an Apache virtualhost configuration
./libscript.sh netctl --listen 80 --proxy / http://localhost:3000 --emit apache
```

### Programmatic Orchestration via REST API (`libscript-rest-api`)

Build and launch the lightweight C11 daemon (`c-rest-framework`, OpenAPI 3.2.0) to orchestrate
LibScript over HTTP:

```sh
# Build and run the REST API daemon
cd libscript-rest-api && mkdir -p build && cd build
cmake .. && cmake --build .
./bin/libscript-rest-api

# Query API status or submit an asynchronous component installation
curl http://127.0.0.1:8080/api/v1/status
curl -X POST http://127.0.0.1:8080/api/v1/installations \
  -H "Content-Type: application/json" \
  -d '{"component_id":"nodejs","version":"22.14.0"}'
```

---

## 7. Multi-Node Cluster Schedulers & Declarative Workloads (`T5`)

Compile and submit declarative workloads (`workloads/schemas/payload.schema.json`)—including
stateless web APIs, stateful services, distributed ML training, search-engine reindexing, and
unikernels—to **Kubernetes**, **Apache Mesos / Marathon**, **HashiCorp Nomad**, **Slurm / Ray**,
**Google XPK**, **MicroVMs**, or **8+ Native OS Init Supervisors**:

```sh
# Compile a workload definition into a target scheduler manifest (YAML/JSON/HCL/systemd)
./libscript.sh workload compile workloads/payloads/web/openedx/payload.json --scheduler kubernetes
./libscript.sh workload compile workloads/payloads/web/openedx/payload.json --scheduler mesos
./libscript.sh workload compile workloads/payloads/web/openedx/payload.json --scheduler nomad

# Submit workloads across multi-node schedulers
./libscript.sh workload submit workloads/payloads/web/openedx/payload.json --scheduler kubernetes
./libscript.sh workload submit workloads/payloads/web/openedx/payload.json --scheduler mesos
./libscript.sh workload submit workloads/payloads/web/openedx/payload.json --scheduler nomad
./libscript.sh workload submit workloads/payloads/ai/vllm/payload.json --scheduler nomad
./libscript.sh workload submit workloads/payloads/ai/ollama/payload.json --scheduler microvm

# Inspect workload status, tail logs, or stop/destroy deployments
./libscript.sh workload status openedx --scheduler kubernetes
./libscript.sh workload logs openedx --scheduler nomad
./libscript.sh workload stop openedx --scheduler mesos
./libscript.sh workload destroy openedx --scheduler kubernetes
```

---

## 8. Cluster Substrates (`T4`) & Stateful HA Constellations (`T5`)

Orchestrate `T4` multi-node cluster substrates (`infrastructure/clusters/`) and `T5` stateful HA
service constellations (`workloads/constellations/`) backed by `T0` distributed lease locking and
split-brain fencing (`engine/consensus/`):

```sh
# Bootstrap T4 cluster-forming substrates
./libscript.sh cluster up infrastructure/clusters/mesos-marathon-ha/topology.json
./libscript.sh cluster up infrastructure/clusters/k8s-marathon-paas/topology.json
./libscript.sh cluster up infrastructure/clusters/k0s-ha/topology.json
./libscript.sh cluster up infrastructure/clusters/gke-tpu-cluster/topology.json

# Bootstrap T5 multi-node stateful High-Availability constellations
./libscript.sh constellation up workloads/constellations/postgres-ha/topology.json
./libscript.sh constellation up workloads/constellations/redis-cluster/topology.json
./libscript.sh constellation up workloads/constellations/valkey-cluster/topology.json
./libscript.sh constellation up workloads/constellations/openedx-ha/topology.json
./libscript.sh constellation up workloads/constellations/minio-distributed/topology.json
./libscript.sh constellation up workloads/constellations/openedx-unikernel-pod/topology.json
./libscript.sh constellation up workloads/constellations/iot-mqtt-edge-pod/topology.json

# Inspect quorum and node state (.topology_state.json)
./libscript.sh constellation status workloads/constellations/postgres-ha/topology.json

# Scale worker/replica pools, drain nodes, or fence a failed leader to promote a replica
./libscript.sh constellation scale workloads/constellations/postgres-ha/topology.json pg-replicas=4
./libscript.sh constellation drain workloads/constellations/postgres-ha/topology.json pg-replicas-2
./libscript.sh constellation failover workloads/constellations/postgres-ha/topology.json pg-primary-0

# Perform a zero-downtime rolling upgrade across the constellation
./libscript.sh constellation upgrade workloads/constellations/postgres-ha/topology.json 16.4

# Destroy constellation and release cloud resources
./libscript.sh constellation destroy workloads/constellations/postgres-ha/topology.json
```

---

## 9. Unified Cross-Cutting Node Traits & Lifecycle Hooks

### Unified Traits (`traits/`)

Apply composable host and sysroot capabilities in deterministic priority order (`storage` ->
`secrets` -> `mesh` -> `firewall` -> `discovery` -> `tls` -> `ingress` -> `logging` -> `metrics` ->
`backup` -> `maintenance`):

```sh
# List all available traits and their priority order
./libscript.sh trait list

# Apply or verify specific traits on the current host or target sysroot
./libscript.sh trait apply storage
./libscript.sh trait apply mesh
./libscript.sh trait apply firewall
./libscript.sh trait apply backup
./libscript.sh trait verify firewall
./libscript.sh trait teardown ingress
```

### Stateful Component Hooks: Backup, Restore, Upgrade & Rollback (`engine/common/hooks.sh`)

```sh
# Physical & multi-tenant backups and point-in-time restores
./engine/common/hooks.sh --exec postgres backup /var/backups/postgres
./engine/common/hooks.sh --exec postgres restore /var/backups/postgres
./engine/common/hooks.sh --exec postgres backup_tenant --tenant acme_corp
./engine/common/hooks.sh --exec postgres restore_tenant --tenant acme_corp

# Stateful application/database version upgrade and atomic downgrade/rollback
./engine/common/hooks.sh --exec postgres upgrade 15 16
./engine/common/hooks.sh --exec postgres rollback 15 16

# Health probes, endpoint announcement, and periodic maintenance
./engine/common/hooks.sh --exec postgres probe readiness
./engine/common/hooks.sh --exec postgres announce
./engine/common/hooks.sh --exec postgres maintenance
```

---

## 10. Testing, Idempotency & Audit Matrix

Verify compliance, boot reliability, and idempotency locally before deploying:

```sh
# 1. Run static compliance audit across all shell and batch scripts
./devtools/audit/audit_standards.sh <path_to_script_or_directory>

# 2. Execute the 2x consecutive execution idempotency matrix
./tests/test_idempotency_matrix.sh

# 3. Headless QEMU & kvikdos boot verification tests for Linux, FreeBSD, illumos, ReactOS, DOS, and RTOS
./tests/os_boot_test.sh build/disk.qcow2 60
./tests/freebsd_boot_test.sh build/freebsd.qcow2 60
./tests/illumos_boot_test.sh build/illumos.qcow2 60
./tests/reactos_boot_test.sh build/reactos.iso 90
./tests/test_dos_kernel_synthesis.sh
./tests/test_qemu_msdos_smoke.sh
./tests/zephyr_boot_test.sh build/zephyr.elf 30
./tests/freertos_boot_test.sh build/freertos.elf 30

# 4. Graphical desktop Wayland and PipeWire headless smoke test
./tests/os_gui_smoke_test.sh build/disk.qcow2

# 5. Air-gapped offline installation verification test
./tests/test_airgap_boot.sh

# 6. Aggregate test markers and update README compatibility table
./tests/update_results.sh
```

---

## 11. Empirical Experiment Plugins & Bento Multi-OS Vagrant Matrix (`experiment`)

The unified `experiment` runner (`./libscript.sh experiment` / `libscript.cmd experiment`) combines
the Open/Closed `experiments/<suite-id>/` plugin engine (`experiments/engine.{sh,cmd}`) with cloud
instance provisioning and the Bento (`SamuelMarks/bento` @ `multi-os-qemu-aarch64`) Vagrant test
matrix across all `498` atomic `T1`/`T2` recipes and `T3`–`T5` subsystems.

### Open/Closed Experiment Plugin Verbs (`experiments/<suite-id>/`)

```sh
# List discovered experiment plugins, validate suite.json schemas, or scaffold a new plugin
./libscript.sh experiment list
./libscript.sh experiment validate
./libscript.sh experiment scaffold my-new-study
./libscript.sh experiment scaffold wordpress --template=installer-e2e

# Run or test self-contained plugins (edgcpp-backends, gemma-4-sql, libtpu-pjrt, openedx, os-component-matrix, win-port)
./libscript.sh experiment test libtpu-pjrt
./libscript.sh experiment run os-component-matrix --update-readme
./libscript.sh experiment run openedx --target-os=windows-11 --pkg-format=msi --pkg-source=github-release
```

### Lifecycle Steps (`a_provision_instance` .. `i_deprovision_instance`)

- **`a_provision_instance`** _(alias `a`)_: Provisions the cloud host (default
  `160-vCPU Standard_D160ads_v7` on Azure), waits for SSH, and syncs LibScript (decoupled from
  `i_deprovision_instance` so multiple target OSs can be tested before teardown).
- **`b_use_bento_fork`** _(alias `0`)_: Clones/checks out `https://github.com/SamuelMarks/bento.git`
  at branch `multi-os-qemu-aarch64`.
- **`c_install_virtualization_stack`** _(alias `1`)_: Installs Vagrant, Packer, Ruby, QEMU,
  VirtualBox, and ISO tools via `synthesis/distro/bento`.
- **`d_deploy_vagrant_box`** _(alias `2`)_: Registers Bento `.box` images and boots
  `vagrant/<target_os>`.
- **`e_snapshot_vagrant_box`** _(alias `3`)_: Saves a clean baseline `vanilla` snapshot of the
  target OS VM.
- **`f_test_libscript_components`** _(alias `4`)_: Runs every component (or filtered `--component`,
  `--version`, `--pkg-mgr`, `--toolchain`), restoring the `vanilla` snapshot before each component
  and running **twice (`2x`)** to verify idempotency.
- **`g_collect_logs`**: Stages structured remote `tests_tmp/` artifacts and experiment reports into
  a clean per-OS remote bundle directory.
- **`h_pull_logs`** _(alias `5`)_: Pulls consolidated remote logs back to the host and writes
  `build/experiment_results/transfer-manifest.json`.
- **`i_deprovision_instance`** _(alias `i`)_: Deprovisions the cloud instance once all target OS
  runs complete.

### Testing a Single Component-Version & Package-Manager on One OS

```sh
# Test postgres 16.2 via apt-get on Debian 13 (using component@version shorthand)
./libscript.sh experiment bento_matrix --target-os=debian-13 --component=postgres@16.2 --pkg-mgr=apt-get

# Or using explicit --steps, --component, and --version flags
./libscript.sh experiment \
  --steps=d_deploy_vagrant_box,e_snapshot_vagrant_box,f_test_libscript_components,g_collect_logs,h_pull_logs \
  --target-os=debian-13 --component=postgres --version=16.2 --pkg-mgr=apt-get

# Test sqlite 3.46.1 built from source with the EDG C/C++ frontend on Alpine 3.24
./libscript.sh experiment --steps=f_test_libscript_components,g_collect_logs,h_pull_logs \
  --target-os=alpine-3.24 --component=sqlite --version=3.46.1 --from-source --toolchain=edgcpp

# Windows Batch equivalent
libscript.cmd experiment bento_matrix --target-os=debian-13 --component=postgres@16.2 --pkg-mgr=apt-get
```

### Testing Multiple OSs Before Deprovisioning

```sh
# 1. Provision the cloud instance once
./libscript.sh experiment a_provision_instance

# 2. Run bento_matrix (steps b..h) across multiple target OSs (steps b and c exit early idempotently on subsequent OSs)
./libscript.sh experiment bento_matrix --target-os=alpine-3.24
./libscript.sh experiment bento_matrix --target-os=debian-13
./libscript.sh experiment bento_matrix --target-os=rockylinux-10.2
./libscript.sh experiment bento_matrix --target-os=freebsd-15.1

# 3. Deprovision the instance when finished
./libscript.sh experiment i_deprovision_instance
```

For the complete parameter reference and architecture diagram, see [EXPERIMENTS.md](EXPERIMENTS.md).

### Zero-Cost TFRC 7-Backend Cloud TPU Matrix (`tpu_matrix` / `benchmark-ml`)

```sh
# Run the 7-backend Gemma 4 TPU matrix from an external ML repository under strict TFRC guardrails
../libscript/libscript.sh experiment tpu_matrix --tfrc-config=./tfrc.policy.json --repo-dir=. \
  --model=google/gemma-4-E4B --backends=all --subsuites=E0,E1,E2,E3,E4

# Or via the unified ML CLI verb
../libscript/libscript.sh benchmark-ml --tfrc-only --tfrc-config=./tfrc.policy.json --backends=all
```

```cmd
:: Windows Batch equivalent
call ..\libscript\libscript.cmd experiment tpu_matrix "--tfrc-config=tfrc.policy.json" "--repo-dir=." "--model=google/gemma-4-E4B" "--backends=all" "--subsuites=E0,E1,E2,E3,E4"
```
