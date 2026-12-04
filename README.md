# 🚀 LibScript: The Universal Substrate & Multi-Tier OS Engine

**From Native Version Manager to Operating System Synthesizer and Multicloud AI Orchestrator.**  
_Native Power. Zero Dependencies. Zero YAML Bloat. Provision Anything, Anywhere._

[![License](https://img.shields.io/badge/license-Apache--2.0%20OR%20MIT%20OR%20CC0-blue.svg)](https://opensource.org/licenses/Apache-2.0)
[![CI Tests](https://github.com/SamuelMarks/libscript/actions/workflows/ci.yml/badge.svg)](https://github.com/SamuelMarks/libscript/actions/workflows/ci.yml)
[![Doc Coverage](https://img.shields.io/badge/doc%20coverage-100%25-brightgreen.svg)](DOCS_ROADMAP.md)

LibScript is a unified software delivery substrate written in pure, zero-dependency POSIX shell
(`/bin/sh`) and native Windows Batch (`.cmd`) / PowerShell (`.ps1`). It bridges the gap between
everyday developer toolchain management and full-system operating system engineering.

Whether you need a lightweight, universal replacement for `nvm`, `pyenv`, `rustup`, and `rvm` (for
everything from Node.js to PostgreSQL), an automated pipeline to export native installers (`.msi`,
`.exe`, `.rpm`, `.deb`, `.pkg`, `.dmg`, `.apk`, `.txz`, `Dockerfile`, `docker-compose.yml`) and disk
images (`qcow2`, `raw-img`), an **OS Bakery** where you can freely choose your target operating
system substrate—synthesizing custom **illumos** (OmniOS / OpenIndiana), **FreeBSD**, **ReactOS**
(Win32 NT), **FreeDOS & MS-DOS** (`1.25` / `2.0` / `4.00` / `1.4`), **Linux** (`glibc` / `musl` /
LFS / UKI), single-address-space **Unikernels** (`OSv`, `MirageOS`, `Unikraft`, `Nanos`, `Rumprun`),
or embedded **RTOS** (`Zephyr`, `FreeRTOS`) images from the same stack—or a multicloud operator to
deploy across Google Cloud, AWS, and Azure, run multi-node clusters (Kubernetes, Apache Mesos,
HashiCorp Nomad), execute batch jobs (ML training, search-engine reindexing), manage stateful
lifecycles (backup/restore, zero-downtime upgrade/downgrade), and orchestrate high-availability
topologies (PostgreSQL HA, Redis HA, RabbitMQ HA), LibScript handles the entire lifecycle through a
single, idempotent interface.

```mermaid
flowchart TD
    subgraph S0["0. Universal Version Managers (T1/T2: nvm / rustup / rvm / pyenv replacement)"]
        direction LR
        r1["Node.js"] ~~~ r2["Python"] ~~~ r3["Rust"] ~~~ r4["Ruby"] ~~~ r5["PostgreSQL"] ~~~ r6["Redis & RabbitMQ"] ~~~ r7["498+ Atomic Recipes (_lib/)..."]
    end

    subgraph S1["1. Native Installers & Container Packages (T3: package-as)"]
        direction LR
        p1[".msi / .exe"] ~~~ p2[".rpm / .deb / .apk / .txz"] ~~~ p3[".pkg / .dmg"] ~~~ p4["Dockerfile"] ~~~ p5["Docker Compose"] ~~~ p6["..."]
    end

    subgraph S2["2. Virtual Machine & Disk Images (T3: package-as)"]
        direction LR
        v1["qcow2"] ~~~ v2["raw-img"] ~~~ v3["vmdk / vdi / vhd"] ~~~ v4["iso / vagrant-box"] ~~~ v5["aws-ami / azure-vhd / gcp-image"] ~~~ v6["..."]
    end

    subgraph S3["3. Kernel, Unikernel & RTOS OS Bakery (T2 + T3)"]
        direction LR
        k1["Linux (glibc / musl / LFS / UKI)"] ~~~ k2["FreeBSD (World, Kernel & ZFS)"] ~~~ k3["illumos (OmniOS / OpenIndiana / ZFS)"] ~~~ k4["ReactOS (Win32 NT i686 / x86_64)"] ~~~ k5["DOS (FreeDOS 1.4 & MS-DOS 1.25/2.0/4.00)"] ~~~ k6["Unikernels (OSv, MirageOS, Unikraft, Nanos, Rumprun)"] ~~~ k7["RTOS (Zephyr & FreeRTOS)"]
    end

    subgraph S4["4. Multicloud & Hardware Accelerator Deployment (T4: infrastructure/)"]
        direction LR
        c1["Google Cloud (GCP)"] ~~~ c2["Amazon Web Services (AWS)"] ~~~ c3["Microsoft Azure"] ~~~ c4["Hetzner / Proxmox / Bare Metal"]
    end

    subgraph S5["5. Multi-Node Cluster Substrates & Schedulers (T4 + T5)"]
        direction LR
        s1["Kubernetes (k8s / k0s / k8s-thw)"] ~~~ s2["Apache Mesos & Marathon"] ~~~ s3["HashiCorp Nomad"] ~~~ s4["Slurm / Ray / XPK"]
    end

    subgraph S6["6. Distributed Batch & AI Jobs (T5: workloads/)"]
        direction LR
        j1["ML Training (TPU / GPU)"] ~~~ j2["Search-Engine Reindexing (Elasticsearch / Meilisearch)"] ~~~ j3["vLLM & JetStream Inference"]
    end

    subgraph S7["7. Stateful Backup & Restore (Plane A: traits/)"]
        direction LR
        b1["Physical & Tenant Backups"] ~~~ b2["CoW Snapshots (ZFS / Btrfs)"] ~~~ b3["Object Storage Sync (S3 / GCS / Azure / Restic)"] ~~~ b4["Point-in-Time Restore"]
    end

    subgraph S8["8. Application Upgrade & Downgrade (T0 + Plane A)"]
        direction LR
        u1["Stateful Schema & Data Migration"] ~~~ u2["Rolling / Blue-Green / Canary"] ~~~ u3["Atomic Version Rollback / Downgrade"]
    end

    subgraph S9["9. High-Availability (HA) Constellations (T5: workloads/constellations/)"]
        direction LR
        h1["PostgreSQL HA (Patroni / etcd)"] ~~~ h2["Redis & Valkey HA (Sentinel / Cluster)"] ~~~ h3["RabbitMQ HA (Quorum Queues)"] ~~~ h4["Split-Brain Fencing & VIP"]
    end

    S0 ==>|Export Packages| S1
    S1 ==>|Assemble Disks| S2
    S2 ==>|Embed & Bake Into| S3
    S3 ==>|Deploy Images Onto| S4
    S4 ==>|Run Multi-Node Clusters| S5
    S5 ==>|Schedule Workloads| S6
    S5 ==>|Snapshot & Ship| S7
    S5 ==>|Migrate & Rollback| S8
    S6 & S7 & S8 ==>|Converge Into| S9
```

---

## 🌟 The Core Experience: Native Version Management (Stage 0)

Before building operating systems or provisioning cloud fleets, developers need clean, isolated,
multi-version runtime environments without installing dozens of separate, conflicting version
managers.

LibScript natively replaces **`nvm`**, **`pyenv`**, **`rustup`**, **`rvm`**, **`sdkman`**,
**`fnm`**, and **`go` version managers** with a single unified, cross-platform CLI covering
everything from **Node.js**, **Python**, **Rust**, and **Ruby** to **PostgreSQL**, **Redis**,
**RabbitMQ**, **Elasticsearch**, and **Kubernetes**.

### ⚡ Why Drop Third-Party Version Managers?

| Capability               | Traditional Managers (`nvm`, `pyenv`, `rustup`)              | LibScript                                                                      |
| :----------------------- | :----------------------------------------------------------- | :----------------------------------------------------------------------------- |
| **Runtime Dependencies** | Requires Node, Python, Ruby, or Curl/Bash hacks              | **Zero external dependencies** (POSIX `/bin/sh` or Windows Batch)              |
| **Windows Support**      | Often requires WSL, MSYS2, or separate tools (`nvm-windows`) | **100% Native Windows Batch (`.cmd`), PowerShell (`.ps1`) & MS-DOS (`dos32`)** |
| **Syntax Consistency**   | Every tool uses different flags, paths, and commands         | **Universal workflow across 498+ recipes, 577+ components & 600+ subsystems**  |
| **Isolation**            | Pollutes `~/.nvm`, `~/.pyenv`, `~/.cargo` separately         | **Standardized sandbox (`${LIBSCRIPT_HOME}/<tool>/<version>`)**                |
| **State & Cleanliness**  | Mutates global profiles (`~/.bashrc`, `~/.zshrc`)            | **`O(1)` `${LIBSCRIPT_HOME}/bin` symlinks + `resolve-env` pin-file walking**   |

### 🛠️ Universal Workflow (`ls-remote`, `install`, `ls`, `use`, `resolve-env`, `uninstall`)

Manage any language, runtime, database, or cluster orchestrator with the exact same universal verbs:

```mermaid
flowchart LR
    subgraph DevShell["Active Shell / Workspace"]
        CMD["./libscript.sh use nodejs 22.14.0"]
        BinFarm["O(1) Active Bin: ~/.libscript/bin"]
    end

    subgraph Sandbox["Isolated LIBSCRIPT_HOME (~/.libscript)"]
        Node20["nodejs/20.0.0/bin/node"]
        Node22["nodejs/22.14.0/bin/node"]
        Py313["python/3.13t/bin/python3"]
        Rust185["rust/1.85.0/bin/rustc"]
        Pg16["postgres/16/bin/postgres"]
    end

    CMD -->|"Syncs Symlinks"| Node22
    Node22 -->|"Zero-Shim O(1) Lookup"| BinFarm
```

```sh
# 1. Query available versions directly from upstream
./libscript.sh ls-remote nodejs
./libscript.sh ls-remote python
./libscript.sh ls-remote rust
./libscript.sh ls-remote ruby
./libscript.sh ls-remote postgres

# 2. Install specific versions side-by-side without global pollution
./libscript.sh install nodejs 22.14.0
./libscript.sh install python 3.12.3
./libscript.sh install rust 1.85.0
./libscript.sh install postgres 16

# 3. Inspect locally installed versions
./libscript.sh ls nodejs
./libscript.sh ls postgres

# 4. Activate a specific version in the current shell session
./libscript.sh use nodejs 22.14.0
./libscript.sh use python 3.12.3

# 5. Clean teardown when done
./libscript.sh uninstall nodejs 20.0.0
```

### 📦 Autonomous Local CLIs

Every component in LibScript is a self-contained package manager. You can execute commands through
the global orchestrator or directly within each component's directory:

```sh
# Autonomous component CLI workflow
./_lib/languages/nodejs/cli.sh ls-remote
./_lib/languages/python/cli.sh install 3.12
./_lib/languages/python/cli.sh use 3.12
./_lib/databases/postgres/cli.sh install 16
./_lib/databases/postgres/cli.sh start
```

### 🔧 Generic 3-Mode Build Substrate & Multi-Compiler C/C++ Matrix

Every component supports three universal installation modes—isolated native binary/sandbox staging,
on-demand ecosystem package manager delegation (`--pkg-mgr=<pm>`), and source compilation
(`--from-source`) across selectable C/C++ toolchains (`gcc`, `clang`, `tcc`, `edgcpp` v7.0.2, or
`--custom-cc=/path/to/cc`):

```sh
# 1. Delegate to any OS or ecosystem package manager (auto-bootstrapping if missing)
./libscript.sh install sqlite latest --pkg-mgr=brew
./libscript.sh install sqlite latest --pkg-mgr=apt-get

# 2. Compile from source with a selectable C/C++ compiler toolchain
./libscript.sh install sqlite 3.46.1 --from-source --toolchain=edgcpp
./libscript.sh install sqlite 3.46.1 --from-source --toolchain=tcc
./libscript.sh install sqlite 3.46.1 --custom-cc=/path/to/my-c-compiler
```

---

## 🏛️ The Six-Tier (`T0`–`T5`) & Orthogonal-Plane Architecture

LibScript organizes systems into six strictly ordered compositional tiers (`T0`–`T5`) and two
orthogonal planes (`Plane A: Traits`, `Plane B: Verification & Control Plane`) to prevent
cross-layer pollution while enabling seamless escalation from a single CLI tool to a multi-node
high-availability cloud cluster.

```mermaid
flowchart TD
    subgraph PlaneB["Plane B: Verification, Benchmarks & Control Plane (experiments/, tests/, libscript-rest-api/)"]
        B_REST["Native C11 HTTP REST API<br/>(OpenAPI 3.2.0 Control Plane)"]
        B_Exp["Open/Closed Experiment Suites<br/>(edgcpp-backends, win-port, libtpu-pjrt, gemma-4-sql, openedx, os-component-matrix)"]
    end

    subgraph T0_T2["T0 Engine & T1/T2 Atomic Recipes (engine/, _lib/)"]
        T0_Core["T0 Core Engine & Solver<br/>(POSIX/Batch Stdlib, Tarjan SCC Solver, Consensus Locks & Fencing)"]
        T1_VM["T1 Userland & Daemon Recipes<br/>(Node.js, Python, Rust, Go, PostgreSQL, Redis, Nginx, kubectl)"]
        T2_Base["T2 OS, Kernel & System Plumbing<br/>(Glibc/Musl, Linux/FreeDOS/MS-DOS/Zephyr/FreeRTOS, Unikernels, systemd/OpenRC/SMF, Wayland/X11)"]
    end

    subgraph T3_Bakery["3. Kernel, Unikernel & RTOS OS Bakery (T2 + T3: _lib/ + synthesis/distro/)"]
        direction LR
        T3_Linux["Linux<br/>(glibc / musl / LFS / UKI)"] ~~~ T3_FreeBSD["FreeBSD<br/>(World, Kernel & ZFS/UFS)"] ~~~ T3_Illumos["illumos<br/>(OmniOS / OpenIndiana / SMF)"] ~~~ T3_ReactOS["ReactOS<br/>(Win32 NT i686 / x86_64)"] ~~~ T3_DOS["FreeDOS & MS-DOS<br/>(1.25 / 2.0 / 4.00 / 1.4)"] ~~~ T3_Uni["Unikernels<br/>(OSv, MirageOS, Unikraft, Nanos, Rumprun)"] ~~~ T3_RTOS["RTOS & MCU<br/>(Zephyr, FreeRTOS, MCUboot)"]
    end

    subgraph T3["T3: Package, VM & Cloud Artifact Synthesis (synthesis/formats/)"]
        T3_Pkg["1. Installer & Container Exporters<br/>(.msi, .exe, .rpm, .deb, .pkg, .dmg, .apk, .txz, Dockerfile, Docker Compose)"]
        T3_Disk["2. VM, Cloud & Firmware Image Factory<br/>(qcow2, raw-img, vmdk, vdi, vhd, iso, dos-floppy, vagrant-box, aws-ami, gcp-image, firmware-bin)"]
    end

    subgraph T4["T4: Infrastructure Providers & Cluster Substrates (infrastructure/ + Plane A traits/)"]
        T4_Cloud["4. Public Clouds, Bare Metal & Cluster Substrates<br/>(GCP, AWS, Azure, Hetzner, Proxmox, k0s-ha, gke-tpu-cluster)"]
        PlaneA_Traits["Plane A: Unified Node Traits<br/>(storage, secrets, WireGuard mesh, firewall, discovery, tls, ingress, backup)"]
    end

    subgraph T5["T5: Workloads, Application Stacks & Stateful Constellations (workloads/)"]
        T5_Sched["5. Multi-Node Workload Schedulers<br/>(Kubernetes, Apache Mesos & Marathon, HashiCorp Nomad, Slurm/Ray, XPK)"]
        T5_Jobs["6. Declarative Workloads & Application Stacks<br/>(Open edX, WordPress, ML Training on TPU/GPU, vLLM Serving)"]
        T5_HA["9. Stateful HA Service Constellations<br/>(postgres-ha, redis-cluster, valkey-cluster, minio-distributed, openedx-ha)"]
    end

    T0_T2 -->|Context Contract: LIBSCRIPT_TARGET_SYSROOT| T3_Bakery
    T0_T2 -->|Stages Portable Payloads| T3
    T3_Bakery -->|Bakes Bootable OS / Kernel Roots Into| T3
    T3 -->|Deploys Baked Images Onto| T4
    T4 -->|Schedules & Converges Onto| T5
    PlaneB -.->|Drives, Verifies & Exposes| T0_T2 & T3 & T4 & T5
```

---

### `T1` & `T2`: Atomic Userland, Cross-Toolchains & OS System Plumbing (`_lib/`)

`T1` and `T2` components are modular, single-software-unit recipes located in `_lib/`. They adhere
to a strict **Context Contract**:

- **Target Sysroot Isolation (`LIBSCRIPT_TARGET_SYSROOT`)**: All builds and staging occur under an
  isolated root prefix without polluting the host.
- **Stage 0 & Stage 1 Toolchain Bootstrapping**:
  - `_lib/toolchains/bootstrap/stage0.sh`: Cross-compiles Binutils Pass 1, standalone GCC Pass 1,
    kernel API headers, and Target LibC into an isolated `/tools` tree.
  - `_lib/toolchains/bootstrap/stage1.sh`: Bootstraps foundational POSIX userland utilities (`dash`,
    `coreutils`, `make`, `patch`, `tar`, `sed`, `grep`, `xz`).
- **Standardized Multi-Arch & Multi-OS Triplets**: Supports `x86_64`, `aarch64`, `riscv64`, `i686`,
  `i586`, `i386`, `i8086`, and embedded MCU ISAs (`armv7m`, `armv8m`, `riscv32`, `xtensa`) paired
  with `glibc`, `musl`, `bsd-libc`, `illumos-libc`, `msvcrt` (ReactOS / Win32), `djgpp-libc` /
  `watcom-libc` / `dos16-libc` (FreeDOS / MS-DOS), `rump-libc`, `mirage-ocaml`, `picolibc`, or
  `newlib`.
- **Comprehensive Ecosystem Catalogs**:
  - **Base Systems & Init Supervisors**: Glibc locales, Musl C library, BusyBox, Toybox,
    `e2fsprogs`, `btrfs-progs`, `xfsprogs`, `eudev`, PAM, Shadow, and pluggable init systems
    (`systemd`, `openrc`, `runit`, `s6`, `dinit`, `sysvinit`, FreeBSD `bsd-rc`, illumos `smf`, macOS
    `launchd`, and Windows/ReactOS `windows-scm`).
  - **Graphics & Display Protocols**: Direct Rendering (`libdrm`, `mesa` Gallium/Vulkan,
    `vulkan-loader`), Wayland core (`wayland`, `wayland-protocols`, `wlroots`, `seatd`, `xwayland`),
    and X11 stacks.
  - **Desktops & Compositors**: Sway, Hyprland, KDE Plasma 6, XFCE4, LXQt, MATE, Openbox, Labwc,
    GNOME, Weston, and display greeters (`greetd`, `sddm`, `gdm`, `lightdm`, `ly`).
  - **Audio & Multimedia**: PipeWire multimedia graph router, `wireplumber`, compatibility shims
    (`pipewire-pulse`, `pipewire-alsa`), PulseAudio, JACK, `sndio`, and ALSA / OSS / Boomer stacks.
  - **Networking & Security Services**: NetworkManager, `systemd-networkd`, `iwd`, `wpa_supplicant`,
    `dhcpcd`, `nftables`, `iptables`, `pf`, and hardened OpenSSH.

---

### `T3`: Image, OS & Artifact Synthesis (`synthesis/`, Stages 1, 2 & 3)

`T3` elevates LibScript from software provisioning to universal artifact packaging and full
operating system synthesis. Instead of locking your stack into a single vendor base image, `T3` lets
you **choose your target operating system substrate (`target.os_family`)**—switching cleanly betwixt
**illumos**, **FreeBSD**, **ReactOS**, **FreeDOS & MS-DOS**, **Linux**, **Unikernels**, and **RTOS**
firmware while exporting native installers and bootable virtual disk images from the ground up.

```mermaid
flowchart TD
    Stack["libscript.json / os-config.json"] --> Solver["engine/solver/resolve_stack.jq<br/>(Tarjan SCC Solver)"]
    Solver --> VFS["Isolated VFS Sandbox<br/>(synthesis/vfs/sysroot/mount_target_vfs.sh)"]

    VFS --> Stage1["1. Native Installers & Containers<br/>(.msi, .exe, .rpm, .deb, .pkg, .dmg, .apk, .txz, Dockerfile, Compose)"]

    subgraph Stage3["3. Kernel, Unikernel & RTOS OS Bakery (T2 + T3)"]
        Choice{"Choose Target<br/>OS / Kernel"}
        B_Linux["Linux<br/>(vmlinuz + UKI, glibc / musl / LFS,<br/>Alpine / Debian / RHEL)"]
        B_FreeBSD["FreeBSD<br/>(buildworld + buildkernel,<br/>ZFS / UFS2, bsd-rc / OpenRC)"]
        B_Illumos["illumos<br/>(OmniOS / OpenIndiana / Tribblix,<br/>ZFS Boot Envs, SMF / pkgsrc)"]
        B_ReactOS["ReactOS<br/>(Win32 NT i686 / x86_64,<br/>RosBE / Unattended ISO)"]
        B_DOS["FreeDOS & MS-DOS<br/>(1.25 / 2.0 / 4.00 / 1.4,<br/>DJGPP / Watcom / WINCMD)"]
        B_Unikernel["Unikernels<br/>(OSv, MirageOS, Unikraft,<br/>Nanos, Rumprun, Solo5)"]
        B_RTOS["RTOS & MCU<br/>(Zephyr, FreeRTOS,<br/>MCUboot Firmware)"]

        Choice --> B_Linux & B_FreeBSD & B_Illumos & B_ReactOS & B_DOS & B_Unikernel & B_RTOS
    end

    VFS --> Choice
    B_Linux & B_FreeBSD & B_Illumos & B_ReactOS & B_DOS & B_Unikernel --> Stage2["2. Bootable VM, Cloud & Distro Disk Images<br/>(qcow2, raw-img, vmdk, vdi, vhd, iso, dos-floppy, vagrant-box, aws-ami, gcp-image)"]
    B_RTOS --> Stage2_FW["Signed Microcontroller Firmware<br/>(firmware-bin, firmware-hex, firmware-uf2, renode-resc)"]
```

#### 1. Export to Native Installers & Container Formats (Stage 1)

Package any software stack or runtime into native OS installers and container definitions via
`package-as`:

```sh
# Windows Installers (.msi and .exe via WiX / msi-rs / NSIS / Inno Setup)
./libscript.sh package-as msi        # Windows Installer (.msi)
./libscript.sh package-as nsis       # Windows NSIS executable (.exe)
./libscript.sh package-as innosetup  # Windows Inno Setup executable (.exe)

# Linux & BSD System Packages (.rpm, .deb, .apk, .txz)
./libscript.sh package-as rpm        # Red Hat / Fedora / Enterprise Linux (.rpm)
./libscript.sh package-as deb        # Debian / Ubuntu (.deb)
./libscript.sh package-as apk        # Alpine Linux (.apk)
./libscript.sh package-as txz        # FreeBSD / illumos archive package (.txz)

# macOS Native Bundles (.pkg, .dmg)
./libscript.sh package-as pkg        # macOS flat installer (.pkg)
./libscript.sh package-as dmg        # macOS disk image (.dmg)

# Container & Multi-Container Orchestration
./libscript.sh package-as docker         # Hermetic multi-stage Dockerfile
./libscript.sh package-as docker-compose # Multi-service docker-compose.yml
./libscript.sh package-as rootfs-tar     # Clean rootfs tarball archive
./libscript.sh package-as tui            # Interactive Terminal UI installer
```

Supports both lightweight **Online (`--online`)** and self-contained **Air-Gapped Offline
(`--offline`)** installer bundles, plus automated cross-platform GUI screenshot capture and running
system verification via `SamuelMarks/msi-rs` (`./devtools/capture_msi_vagrant_matrix.sh` and
`./devtools/verify_screenshots.sh`).

#### 2. Export to Virtual Machine & Raw Disk Images (Stage 2)

```sh
# Generate compressed & raw virtual machine disks
./libscript.sh package-as qcow2            # QEMU / KVM / Proxmox (qcow2)
./libscript.sh package-as raw-img          # Partitioned bare-metal / cloud disk image (raw-img)
./libscript.sh package-as vmdk             # VMware ESXi / Workstation (vmdk)
./libscript.sh package-as vdi              # Oracle VirtualBox (vdi)
./libscript.sh package-as hyperv-vhd       # Microsoft Hyper-V (VHD / VHDX)
./libscript.sh package-as proxmox-template # Proxmox VE template image
./libscript.sh package-as vagrant-box      # Vagrant Box (QEMU / Libvirt / VirtualBox)
./libscript.sh package-as iso              # Live bootable hybrid ISO (UEFI + BIOS, SquashFS + OverlayFS)
./libscript.sh package-as dos-floppy       # Rootless bootable FAT12 floppy image (.img)

# Direct cloud & modular OS distribution image synthesis
./libscript.sh package-as aws-ami          # Amazon AWS AMI image
./libscript.sh package-as azure-vhd        # Microsoft Azure VHD image
./libscript.sh package-as gcp-image        # Google Cloud Platform image
./libscript.sh package-as linux-distro     # Modular Linux (glibc / musl / LFS) distribution image
./libscript.sh package-as freebsd-distro   # Modular FreeBSD distribution image
./libscript.sh package-as illumos-distro   # Modular illumos / SunOS ZFS distribution image
./libscript.sh package-as reactos-distro   # Modular ReactOS (i686 / x86_64) Win32 NT distribution image
./libscript.sh package-as dos-distro       # Modular FreeDOS (1.3/1.4) & MIT MS-DOS (1.25/2.0/4.00) image
./libscript.sh package-as unikernel-distro # Modular Unikernel (OSv / MirageOS / Unikraft / Nanos / Rumprun) image
./libscript.sh package-as rtos-distro      # Modular RTOS (Zephyr / FreeRTOS) firmware image
```

Automates virtual disk provisioning (`synthesis/disk/`) with UEFI (GPT + ESP), Hybrid BIOS/UEFI, or
rootless CHS/LBA MBR/floppy partitioning, **LUKS2** full-disk encryption (`argon2id`), and **Ext4**,
**Btrfs** (`@`, `@home`, `@snapshots`), **XFS**, **FAT12/FAT16/FAT32/NTFS**, or **ZFS** filesystems.

#### 3. Kernel, Unikernel & RTOS OS Bakery (`T2` + `T3`)

A core capability of LibScript is **selectable operating system synthesis**: instead of assuming
every workload must run on a generic Linux base image, a single declarative profile
(`os-config.json` / `target.os_family`) lets you **choose betwixt `illumos`, `FreeBSD`, `ReactOS`,
`FreeDOS` / `MS-DOS`, `Linux`, single-address-space `Unikernels`, and embedded `RTOS`
firmware**—matching the exact kernel, ABI, filesystem, and supervision model your workload demands:

| Target Family     | `target.os_family`                                 | LibC / Runtime & Supervision                                                            | Storage, Boot & Security                                                         | Exporters & Profile Catalogs                                                                             |
| :---------------- | :------------------------------------------------- | :-------------------------------------------------------------------------------------- | :------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------------------- |
| **Linux**         | `linux-glibc`, `linux-musl`, `microvm-firecracker` | `glibc` / `musl` / `nolibc`; `systemd`, `openrc`, `runit`, `s6`, `dinit`, `sysvinit`    | Ext4, Btrfs, XFS, ZFS, LUKS2; UKI `.efi`, GRUB2, `systemd-boot`, Limine          | `linux-distro`, `linux-kernel`, `qcow2`, `iso`, `direct-kernel`; `synthesis/profiles/{linux,lfs}/`       |
| **FreeBSD**       | `freebsd`                                          | `bsd-libc`; `bsd-rc`, `openrc`, `runit`, `s6`, `dinit`                                  | ZFS-on-root (`zroot`) or UFS2; FreeBSD `loader.efi`                              | `freebsd-distro`, `bsd-img`; `synthesis/profiles/freebsd/`                                               |
| **illumos**       | `illumos`                                          | `illumos-libc` / `sunos-libc`; SMF (`svc.startd`), `runit`, `s6`, `dinit`               | ZFS root pools (`rpool`) & Boot Environments (`beadm`); IPS / `pkgsrc` / `zap`   | `illumos-distro`, `zfs-stream`; `synthesis/profiles/illumos/`                                            |
| **ReactOS**       | `reactos`                                          | Win32 NT ABI (`msvcrt`); Windows SCM (`services.exe`)                                   | FAT32 / Btrfs; Freeldr (`unattend.inf` + `firstboot.cmd`)                        | `reactos-distro`; `synthesis/profiles/reactos/`                                                          |
| **DOS (Free/MS)** | `freedos`, `msdos`                                 | `djgpp-libc`, `watcom-libc`, `dos16-libc`; `WINCMD.EXE` / `WINCMD.COM` / `AUTOEXEC.BAT` | Rootless FAT12 / FAT16 BIGDOS / FAT32 LBA; `KERNEL.SYS` / `IO.SYS` + `MSDOS.SYS` | `dos-distro`, `dos-{floppy,iso,qcow2,raw,vhd,vmdk,vagrant-box}`; `synthesis/profiles/dos/`               |
| **Unikernels**    | `unikernel-{osv,mirageos,unikraft,nanos,rumprun}`  | Single-address-space (`rump-libc`, `mirage-ocaml`, Linux PIE/ELF)                       | ZFS / ROFS / CPIO / Solo5 (`hvt`/`spt`), UEFI/GPT, Hyper-V Gen2 VHD              | `unikernel-distro`, `unikernel`; `synthesis/profiles/unikernel/`                                         |
| **RTOS & MCU**    | `rtos-zephyr`, `rtos-freertos`                     | `picolibc`, `newlib`, `zephyr-minimal`, `freertos-none`, WAMR Wasm                      | LittleFS, static memory safety (`static_only`), MCUboot cryptographic signing    | `rtos-distro`, `firmware-{bin,elf,hex,uf2}`, `mcuboot-signed`, `renode-resc`; `synthesis/profiles/rtos/` |

##### Linux Kernel, UKI & Custom Distro Bakery (`_lib/kernel/linux/`, `synthesis/distro/linux/`)

- Cryptographically verifies upstream kernel sources, merges modular `.cfg` fragments (`virtio.cfg`,
  `wayland_drm.cfg`, `sound.cfg`, `zfs.cfg`), compiles `bzImage` + `dtbs` across selectable C
  compilers (`gcc`, `clang`, `tcc`, `edgcpp`, `custom-cc`), packs a `zstd -19` `initramfs`, and
  signs single-file `.efi` Unified Kernel Images (UKI) with GRUB2, `systemd-boot`, or Limine
  (`./libscript.sh package-as linux-kernel` and `./libscript.sh package-as linux-distro`).
- Synthesizes complete custom distributions from scratch (`Alpine`-style `musl` + `apk`,
  `Debian`-style `dpkg`/`apt`, `Red Hat`-style `rpm`/`dnf`, and multi-stage Linux From Scratch
  `synthesis/profiles/lfs/` appliances) with headless server or Wayland/X11 desktop stacks (`Sway`,
  `Hyprland`, `KDE Plasma 6`, `XFCE4`, `GNOME`).

##### FreeBSD Kernel, World & ZFS Distro Bakery (`synthesis/distro/freebsd/`)

- Automates FreeBSD 15.x source checkout, isolated `buildworld` and `buildkernel` compilation, and
  modular `pkg(8)` release staging (`./libscript.sh package-as freebsd-distro` and `bsd-img`).
- Supports ZFS-on-root (`zroot`) or UFS2 layouts, pluggable service supervisors (`bsd-rc`, `openrc`,
  `runit`, `s6`, `dinit`), `doas`/`sudo` RBAC, and headless cloud or graphical workstations (`Sway`,
  `KDE Plasma 6`, `XFCE4`, `Labwc`, `LXQt`, `GNOME`) with `drm-kmod` and OSS/PipeWire audio.

##### illumos ZFS Boot-Environment & SMF Distro Bakery (`synthesis/distro/illumos/`)

- Synthesizes bootable **OmniOS**, **OpenIndiana**, and **Tribblix** illumos distributions with
  canonical ZFS root pools (`rpool`), atomic boot environments (`beadm`), Solaris RBAC profiles, and
  IPS (`pkg`), Joyent `pkgin`/`pkgsrc`, or `zap` package catalogs
  (`./libscript.sh package-as illumos-distro`).
- Supports native illumos **SMF** (`svc.startd`) alongside `runit`, `s6`, and `dinit`, plus headless
  cloud servers (`minimal-server`, `zfs-cloud`), `pkgsrc` developer workstations, and X11 desktops
  (`MATE`, `XFCE4`, and classic `CDE` via `cde-retro-x11.json`).

##### ReactOS Win32 NT Kernel & Distro Bakery (`synthesis/distro/reactos/`, `rosbe`, `rapps`)

- Synthesizes reproducible, unattended 32-bit (`i686`) and 64-bit (`x86_64`) open-source **Win32
  NT** operating system images (`synthesis/profiles/reactos/*.json`,
  `synthesis/schemas/execution-plan.reactos.schema.json`) via either fast upstream BootCD/LiveCD ISO
  repacking or full **RosBE** (`_lib/toolchains/rosbe/`) CMake/Ninja source compilation with strict
  PE header bitness verification (`./libscript.sh package-as reactos-distro`).
- Pre-bakes unattended `unattend.inf` + `firstboot.cmd` provisioning, Btrfs or FAT32 boot volumes,
  offline **RAPPS** (`_lib/package-managers/rapps/`) catalogs, silent `.msi` packages, and native
  PowerShell-free LibScript `.cmd` recipes.

##### FreeDOS & MIT MS-DOS Real-Mode / DPMI Distro Bakery (`_lib/kernel/{freedos,msdos}/`, `synthesis/distro/dos/`)

- Synthesizes reproducible, rootless bootable **FreeDOS** (`1.3`, `1.4`) and **Microsoft MIT
  MS-DOS** (`1.25`, `2.0`, `4.00`) floppy (`FAT12`) and partitioned hard-disk (`FAT16 BIGDOS` /
  `FAT32 LBA`) images (`synthesis/profiles/dos/*.json`,
  `synthesis/schemas/execution-plan.dos.schema.json`) via `./libscript.sh package-as dos-distro`.
- Bridges all three DOS capability strata (`dos32-dpmi`, `dos16-handle`, `dos16-fcb`) with
  **`win-cmd-rs`** (`WINCMD.EXE` + `CWSDPMI`), **`win-cmd-asm`** (`WINCMD.COM` / `WINCMD1.COM` + 17
  CRT-free 8086 utilities), **DJGPP** (`bash` + `coreutils`), **OpenWatcom** (`DOS32A`),
  `dos-pktdrv` + `Watt-32` networking, and headless `kvikdos` / QEMU verification.

##### Single-Address-Space Unikernel Bakery (`_lib/unikernels/`, `synthesis/profiles/unikernel/`)

- Embeds staged applications directly into specialized single-address-space unikernels across
  **`OSv`**, **`MirageOS`**, **`Unikraft`**, **`Nanos`** (NanoVMs), and **`Rumprun`** (NetBSD rump
  kernels) with **`Solo5`** (`hvt`/`spt`) hypervisor tenders
  (`./libscript.sh package-as unikernel-distro` / `unikernel`), UEFI/GPT & Hyper-V Gen2 VHD
  cloud-boot disks (`--format uefi-gpt|azure-vhd`), and Firecracker microVM appliances.
- Ships turnkey profiles (`osv-cloud-runtime.json`, `unikraft-nginx-redis.json`,
  `unikernel-mirageos-https.json`, `unikernel-nanos-postgres.json`, `unikernel-rumprun-redis.json`)
  plus the 8-appliance `synthesis/profiles/unikernel/openedx/*.json` pod constellation.

##### Real-Time Operating Systems (RTOS) & MCU Firmware Bakery (`_lib/kernel/zephyr/`, `_lib/kernel/freertos/`)

- Synthesizes deterministic **`Zephyr`** (Kconfig + Devicetree + `west`) and **`FreeRTOS`** (C11
  `FreeRTOSConfig.h` + `freertos-plus-tcp` + `coreMQTT` + `LittleFS`) firmware across ARM Cortex-M
  (`armv7m`/`armv8m`), RISC-V (`riscv32`/`riscv64`), Xtensa, and QEMU/Renode/POSIX simulators.
- Supports `picolibc` / `newlib` toolchains, static allocation safety (`static_only`), WAMR
  WebAssembly edge runtimes (`zephyr-wamr-edge-appliance.json`), and cryptographic **MCUboot** image
  signing (`./libscript.sh package-as rtos-distro`, `firmware-bin`, `firmware-uf2`,
  `mcuboot-signed`).

```sh
# Choose betwixt illumos, FreeBSD, ReactOS, DOS, Linux, Unikernels, and RTOS profiles
./libscript.sh config os --profile=illumos/minimal-server --export=illumos-os.json
./libscript.sh config os --profile=freebsd/freebsd-server-standard --export=freebsd-os.json
./libscript.sh config os --profile=reactos/desktop-classic-i686 --export=reactos-os.json
./libscript.sh config os --profile=dos/freedos-1.4-djgpp-i586 --export=freedos-os.json
./libscript.sh config os --profile=dos/msdos-4.0-djgpp-i586 --export=msdos-os.json
./libscript.sh config os --profile=linux/linux-minimal-headless-musl --export=linux-os.json
./libscript.sh config os --profile=linux/linux-kernel-gcc-tiny --export=linux-kernel.json
./libscript.sh config os --profile=unikernel/osv-cloud-runtime --export=unikernel-os.json
./libscript.sh config os --profile=rtos/zephyr-cortex-m3-mcuboot-signed --export=zephyr-rtos.json
./libscript.sh config os --profile=rtos/freertos-riscv64-static-safety --export=freertos-rtos.json

# Bake any chosen kernel, OS, unikernel, or RTOS firmware via the uniform `package-as` syntax
./libscript.sh package-as illumos-distro   --profile illumos-os.json    --format qcow2
./libscript.sh package-as freebsd-distro   --profile freebsd-os.json    --format qcow2
./libscript.sh package-as reactos-distro   --profile reactos-os.json    --format qcow2
./libscript.sh package-as dos-distro       --profile freedos-os.json    --format qcow2
./libscript.sh package-as dos-distro       --profile msdos-os.json      --format raw
./libscript.sh package-as linux-distro     --profile linux-os.json      --format qcow2
./libscript.sh package-as linux-kernel     --profile linux-kernel.json  --format direct-kernel
./libscript.sh package-as unikernel-distro --profile unikernel-os.json  --format elf
./libscript.sh package-as rtos-distro      --profile zephyr-rtos.json   --format firmware-bin
./libscript.sh package-as rtos-distro      --profile freertos-rtos.json --format firmware-elf
```

---

### `T4`: Multicloud Infrastructure & Cluster Substrates (`infrastructure/`, Stage 4)

`T4` deploys synthesized OS images, unikernels, containers, and cluster substrates directly onto
**Google Cloud (GCP)**, **Amazon Web Services (AWS)**, **Microsoft Azure**, as well as **Hetzner
Cloud**, **Proxmox VE**, and local hypervisors.

```sh
# Deploy onto Google Cloud (GCP)
./libscript.sh provision gcp prod-cluster vpc-main us-central1-a ./ ~/app
./libscript.sh infrastructure core gcp firewall create allow-ingress --network vpc-main --allow tcp:80,tcp:443

# Deploy onto Amazon Web Services (AWS)
./libscript.sh provision aws prod-cluster vpc-main us-east-1 ./ ~/app
./libscript.sh infrastructure core aws network create vpc-main

# Deploy onto Microsoft Azure
./libscript.sh provision azure prod-cluster rg-east eastus ./ ~/app
./libscript.sh infrastructure core azure node deploy worker-node-01 rg-east ./src ~/app

# Git-driven deployment, Marketplace offer publishing & multi-app remote host deployment
./libscript.sh deploy ./
./libscript.sh deploy-remote deploy@prod.example.com ./
./libscript.sh publish-marketplace workloads/constellations/openedx-unikernel-pod/marketplace/offer.json --clouds=aws,azure,gcp --stage-only

# Clean multicloud teardown
./libscript.sh deprovision aws prod-cluster vpc-main us-east-1
```

---

### T4 & T5: Multi-Node Schedulers, Jobs, Lifecycle & High Availability (Stages 5–9)

Once images are running on cloud or bare-metal nodes, LibScript coordinates multi-node clusters,
batch jobs, stateful lifecycle operations, and high-availability consensus topologies.

```mermaid
flowchart LR
    subgraph Schedulers["5. Multi-Node Cluster Schedulers"]
        K8s["Kubernetes<br/>(k8s / k0s / k8s-thw / k8s-marathon)"]
        Mesos["Apache Mesos<br/>(& Marathon v2 PaaS)"]
        Nomad["HashiCorp Nomad<br/>(docker & raw_exec)"]
    end

    subgraph Workloads["6, 7 & 8. Jobs & Lifecycle Operations"]
        Jobs["6. Batch & AI Jobs<br/>(ML Training, Search Reindexing)"]
        Backup["7. Backup & Restore<br/>(CoW Snapshots, S3/GCS/Restic)"]
        Upgrade["8. Upgrade & Downgrade<br/>(Rolling Migration & Rollback)"]
    end

    subgraph HA["9. High-Availability Topologies"]
        PG_HA["PostgreSQL HA<br/>(Patroni + etcd Raft)"]
        Redis_HA["Redis & Valkey HA<br/>(Sentinel & 16384-Slot Cluster)"]
        RMQ_HA["RabbitMQ HA<br/>(Quorum Queues & Clustering)"]
    end

    Schedulers ==>|Orchestrates| Workloads
    Schedulers ==>|Maintains Quorum| HA
    Workloads ==>|Protects & Updates| HA
```

#### 5. Multi-Node Cluster Orchestration: Kubernetes, Mesos & Nomad (Stage 5)

Run multiple synthesized images side-by-side across multi-node clusters using first-class `T1`/`T4`
cluster substrates and the `T5` declarative workload compiler (`workloads/engine.sh`):

- **Kubernetes (`kubectl`, `kubernetes-k0s`, `kubernetes-thw`, `k8s-marathon-paas`)**: Upstream
  Kubernetes CLI, zero-friction `k0s`, Kubernetes The Hard Way (`kubernetes-thw`), and the
  Marathon-equivalent PaaS controller (`k8s-marathon-paas`) translating `payload.json` into
  `Deployment`, `StatefulSet`, `Job`, `Service`, and `Ingress` manifests.
- **Apache Mesos & Marathon (`mesos`, `marathon`)**: Two-level distributed systems kernel with
  ZooKeeper quorum leader election (`infrastructure/clusters/mesos-marathon-ha/topology.json`),
  supporting both `DOCKER` and `MESOS` Universal Containerizer / native LibScript sandboxes.
- **HashiCorp Nomad (`nomad`)**: Unified multi-node orchestrator scheduling containerized (`docker`)
  and isolated native (`raw_exec`) service and batch allocations across Linux, macOS, FreeBSD, and
  Windows.

```sh
# Provision multi-node schedulers side-by-side via native version managers
./libscript.sh install kubectl latest
./libscript.sh install mesos 1.11.0
./libscript.sh install nomad 1.9.0

# Bring up T4 multi-node Mesos+Marathon or Kubernetes HA cluster substrates
./libscript.sh cluster up infrastructure/clusters/mesos-marathon-ha/topology.json
./libscript.sh cluster up infrastructure/clusters/k8s-marathon-paas/topology.json
./libscript.sh cluster up infrastructure/clusters/k0s-ha/topology.json

# Compile and submit the exact same workload payload to Kubernetes, Mesos, or Nomad
./libscript.sh workload submit workloads/payloads/web/openedx/payload.json --scheduler kubernetes
./libscript.sh workload submit workloads/payloads/web/openedx/payload.json --scheduler mesos
./libscript.sh workload submit workloads/payloads/web/openedx/payload.json --scheduler nomad
```

#### 6. Deploying Distributed Jobs: ML Training & Search-Engine Reindexing (Stage 6)

Schedule one-shot or recurring batch, AI training, and indexing jobs (`"type": "batch"` or
`"type": "ai-training"`) across Kubernetes Jobs, Nomad Batch allocations, Mesos tasks, Slurm/Ray, or
Google Cloud TPU Pods (`xpk`):

- **Distributed ML Training & Inference**:
  - Orchestrates multi-slice TPU Pod and multi-worker lockstep training (`v4-128`, `v5p-2048`) via
    GKE + `xpk` and `tpu_vm` (`workloads/payloads/ai/gke-xpk-training/payload.json`,
    `workloads/ai/tpu-trainer/`, `workloads/ai/inference-router/`).
  - Pre-wires 4-role regional GCS ML buckets (`traits/storage/gcs_ml.{sh,cmd}`),
    [GCS FUSE](https://cloud.google.com/storage/docs/gcs-fuse) dataset streaming,
    [TensorBoard](https://www.tensorflow.org/tensorboard) telemetry, and high-throughput serving via
    [`vLLM`](https://github.com/vllm-project/vllm),
    [`JetStream`](https://github.com/google/JetStream), and [`Ollama`](https://ollama.com/).
- **Search-Engine Reindexing & Full-Stack Web Payloads**:
  - Provisions and manages **Elasticsearch** (`_lib/search/elasticsearch`) and **Meilisearch**
    (`_lib/search/meilisearch`), executing zero-downtime index rebuilds, alias swaps, and multi-tier
    application workloads (`workloads/payloads/web/openedx/payload.json`,
    `workloads/payloads/ai/vllm/payload.json`) across Kubernetes, Nomad, or Mesos.

```sh
# Submit a distributed ML training job to GKE TPU slices (XPK), Slurm/Ray, or Nomad
./libscript.sh workload submit workloads/payloads/ai/gke-xpk-training/payload.json --scheduler xpk
./libscript.sh workload submit workloads/payloads/ai/gke-xpk-training/payload.json --scheduler slurm_ray

# Submit AI inference & web application payloads to Nomad, Kubernetes, or Mesos
./libscript.sh workload submit workloads/payloads/ai/vllm/payload.json --scheduler nomad
./libscript.sh workload submit workloads/payloads/ai/vllm/payload.json --scheduler kubernetes
./libscript.sh workload submit workloads/payloads/web/openedx/payload.json --scheduler mesos

# Run declarative ML training, evaluation, benchmarking, and inference via the unified ML CLI
./libscript.sh train libscript.json --target gke-xpk
./libscript.sh eval-ml libscript.json --target gcp-tpu-vm
./libscript.sh benchmark-ml libscript.json --backends=all --dry-run
./libscript.sh infer libscript.json --backend vllm
./libscript.sh serve-ml libscript.json --backend ollama
```

#### 7. Stateful Backup & Restore (Stage 7)

LibScript unifies physical instance snapshots, logical multi-tenant backups, Copy-on-Write (CoW)
filesystem snapshots, and encrypted off-site object storage replication (`traits/backup/` &
`engine/common/hooks.sh`):

- **Physical & Multi-Tenant Hooks**: Every stateful component (`postgres`, `redis`, `valkey`,
  `mariadb`, `mysql`, `mongodb`, `sqlite`, `etcd`, `openbao`) implements `hooks/backup`,
  `hooks/restore`, `hooks/backup_tenant`, and `hooks/restore_tenant` with SHA-256 manifest
  verification.
- **Filesystem CoW Snapshots**: Atomic ZFS and Btrfs snapshots via `traits/backup/cow_snapshot.sh`.
- **Multi-Backend Cloud Shipping**: Automated encryption and upload to `s3://`, `gs://`, `azure://`,
  `rclone://`, `restic://`, and `borg://` via `traits/backup/ship.sh`, scheduled continuously via
  `traits/maintenance/`.

```sh
# Execute a physical or tenant-scoped backup with SHA-256 manifest verification
./engine/common/hooks.sh --exec postgres backup /var/backups/postgres
./engine/common/hooks.sh --exec postgres backup_tenant --tenant acme_corp

# Take an atomic ZFS/Btrfs CoW snapshot and ship encrypted backups to S3 / GCS / Azure
./libscript.sh trait apply backup
./traits/backup/orchestrate.sh /var/backups/postgres postgres
./traits/backup/ship.sh /var/backups/postgres s3://my-enterprise-backups/pg

# Verify manifest checksums and restore state
./engine/common/hooks.sh --exec postgres restore /var/backups/postgres
```

#### 8. Application Upgrade & Downgrade / Rollback (Stage 8)

Transition applications and stateful clusters between versions safely with zero-downtime rollout
strategies and deterministic rollback hooks:

- **Stateful Upgrade & Downgrade (`hooks/upgrade` & `hooks/rollback`)**: Executes automated data
  directory and schema migrations when moving forward (`upgrade`), and atomic state reversion when
  downgrading or recovering from a failed deployment (`rollback`).
- **Cluster-Wide Rolling Upgrades (`workloads/constellations/engine.sh upgrade`)**: Orchestrates
  epoch-tracked rolling upgrades across multi-node topologies with `RollingUpdate`, `BlueGreen`, or
  `Recreate` strategies and health-probe gating (`hooks/probe readiness`).
- **Instant Side-by-Side Version Switching**: Switch active runtime versions instantly via
  `./libscript.sh use <component> <version>`.

```sh
# Upgrade a stateful component across versions (with automatic data/schema migration)
./engine/common/hooks.sh --exec postgres upgrade 15 16

# Atomically downgrade / roll back to the previous version if a deployment check fails
./engine/common/hooks.sh --exec postgres rollback 15 16

# Perform a zero-downtime rolling upgrade across an entire multi-node HA cluster topology
./libscript.sh constellation upgrade workloads/constellations/postgres-ha/topology.json 16.4
```

#### 9. High-Availability (HA) Constellations: PostgreSQL HA, Redis HA & RabbitMQ HA (Stage 9)

`T5` (`workloads/constellations/`) orchestrates multi-node stateful service constellations with
distributed lease locking (`engine/consensus/lock.sh`), encrypted **WireGuard** mesh overlays
(`traits/mesh/`), automated split-brain fencing (`cloud-api-poweroff`, `vpc-nic-detach`,
`storage-lease-revoke` in `engine/consensus/fence.sh`), and VIP/DNS ingress routing (`netctl`):

- **PostgreSQL HA (`workloads/constellations/postgres-ha/`)**: Multi-node primary/replica streaming
  replication orchestrated with **Patroni**, **etcd** Raft quorum, **PgBouncer** connection pooling,
  and automated leader failover.
- **Redis HA & Valkey HA (`workloads/constellations/redis-cluster/`,
  `workloads/constellations/valkey-cluster/`)**: Distributed in-memory caching with **Redis
  Sentinel** quorum failover and 16384-hash-slot cluster sharding over encrypted WireGuard peering.
- **RabbitMQ HA (`_lib/message-brokers/rabbitmq/` + HA Constellations)**: Multi-node Erlang cookie
  clustering, Raft-backed **Quorum Queues**, mirrored exchanges, and `netctl` AMQP load balancing.
- **Distributed Storage, Enterprise Web & Edge Constellations**: Turnkey `T5` constellations for
  `openedx-ha` (multi-node Open edX LMS/CMS + Celery + MariaDB/MongoDB/Redis/Meilisearch HA),
  `openedx-unikernel-pod` (8-appliance NanoVMs/OSv/Unikraft constellation), `iot-mqtt-edge-pod`, and
  `minio-distributed` (erasure-coded object storage), scheduling onto `T4` cluster substrates
  (`mesos-marathon-ha`, `k8s-marathon-paas`, `k0s-ha`, `gke-tpu-cluster`).

```sh
# Provision High-Availability PostgreSQL, Redis, Valkey, and Open edX constellations
./libscript.sh constellation up workloads/constellations/postgres-ha/topology.json
./libscript.sh constellation up workloads/constellations/redis-cluster/topology.json
./libscript.sh constellation up workloads/constellations/valkey-cluster/topology.json
./libscript.sh constellation up workloads/constellations/openedx-ha/topology.json

# Provision and cluster RabbitMQ HA nodes
./libscript.sh install rabbitmq latest
./libscript.sh start rabbitmq

# Inspect quorum health, scale worker pools, or fence a failed primary to promote a replica
./libscript.sh constellation status workloads/constellations/postgres-ha/topology.json
./libscript.sh constellation scale workloads/constellations/postgres-ha/topology.json pg-replicas=4
./libscript.sh constellation failover workloads/constellations/postgres-ha/topology.json pg-primary-0
```

#### 🌐 Built-in PaaS, Universal Routing (`netctl`) & `Plane B` Control Plane (`libscript-rest-api`, `experiments/`)

Turn raw virtual machines or bare-metal servers into self-healing application platforms and run
reproducible cross-OS empirical campaigns:

- **Universal Reverse Proxy**: Define routes, static directories, and proxy passes once; emit
  configurations for Nginx, Caddy, Apache, Traefik, or Windows IIS.
- **Automatic TLS**: Automated certificate acquisition and renewal via Let's Encrypt / Certbot.
- **Native OS Daemon Supervision**: Automatically generates and registers system services
  (`systemd`, `openrc`, `runit`, `s6`, `dinit`, `sysvinit`, and `bsd-rc` on Linux/FreeBSD, `launchd`
  on macOS, `smf` on illumos, and Windows Service Manager on Windows/ReactOS).
- **HTTP REST API Daemon (`libscript-rest-api/`, `Plane B`)**: Native C11 HTTP server
  (`c-rest-framework`, OpenAPI 3.2.0) for programmatic component provisioning, background job
  tracking, and remote orchestration.
- **Open/Closed Experiment Suites (`experiments/`, `Plane B`)**: Self-contained benchmark and
  verification plugins (`edgcpp-backends`, `win-port`, `libtpu-pjrt`, `gemma-4-sql`, `openedx`, and
  `os-component-matrix`) driven via `./libscript.sh experiment`.

```sh
# Define ingress routes and emit an Nginx configuration instantly
./libscript.sh netctl --listen 80 --listen 443 --proxy /api http://localhost:8080 --static / /var/www --emit nginx

# Discover, validate, and execute Plane B empirical experiment suites
./libscript.sh experiment list
./libscript.sh experiment validate edgcpp-backends
```

---

## ☸️ Declarative Stacks: `libscript.json`

Combine software versions, database provisioning, application service daemons, lifecycle hooks, and
ingress routing in a single declarative manifest governed by
[`libscript.schema.json`](libscript.schema.json):

```json
{
  "name": "enterprise-microservice",
  "version": "1.0.0",
  "domain": "api.example.com",
  "deps": {
    "nodejs": ">=22.0.0",
    "postgres": "16",
    "valkey": "latest"
  },
  "databases": [
    {
      "engine": "postgres",
      "name": "app_prod",
      "user": "app_user",
      "password_env": "DB_PASSWORD",
      "migration_dir": "./migrations"
    }
  ],
  "services": [
    {
      "name": "api-server",
      "command": "node server.js",
      "port": 8080,
      "health_check": {
        "url": "http://127.0.0.1:8080/health",
        "expect_status": 200
      }
    }
  ],
  "ingress": {
    "provider": "nginx",
    "tls": "letsencrypt"
  }
}
```

The underlying constraint solver (`engine/solver/resolve_stack.jq`) resolves dependencies across
tiers (`deps` / `dependencies`) and uses Tarjan's Strongly Connected Components (SCC) algorithm to
identify and break circular build cycles automatically.

---

## 🔒 Rigorous Engineering Standards & Safety Invariants

LibScript is built for mission-critical, enterprise, and air-gapped environments:

1. **Dual-Platform Parity**: Every `.sh` script has an exact `.cmd` companion.
2. **Canonical Preamble & Recursion Guards**: All scripts enforce canonical `THIS_FILE=` path
   resolution and re-entrant `STACK` guards to prevent recursion loops.
3. **100% Documentation Coverage**: Every script includes structured `## Overview` and `## Usage`
   headers in its first 30 lines.
4. **Universal Idempotency**: All operations check state stamps (`.built`, `.installed`,
   `.configured`) and pass 2x consecutive execution without mutating state.
5. **Air-Gapped Modality**: Full offline capability via ahead-of-time cache hydration
   (`synthesis/msi/hydrate_offline_cache.*` / `./libscript.sh hydrate-cache`) and checksum
   verification (`offline_bundle.json`).
6. **Git Safety Invariant**: Automated test suites and CI pipelines are strictly prohibited from
   invoking `git push`.

Verify all standards locally using the built-in audit harnesses:

```sh
# Run static engineering standards, T0-T5 DAG boundaries, POSIX/Batch compliance, schema coverage, version manager contract, and 100% doc coverage audits
./devtools/audit/audit_standards.sh --all
./devtools/audit/audit_tiers.sh --all
./devtools/audit/doc_coverage.sh --strict
./devtools/audit/audit_version_manager.sh
./devtools/audit/audit_posix.sh --all
./devtools/audit/audit_cmd.sh --all
./devtools/audit/audit_schema_vars.sh --all
./devtools/audit/audit_stacks.sh
./devtools/audit/ice_validation.sh
```

---

## ⚡ Quick Start: 3 Minutes to Power

```sh
# 1. Clone the repository
git clone https://github.com/SamuelMarks/libscript.git
cd libscript

# 2. Use as a native version manager (instant Node & Python switching)
./libscript.sh install nodejs 22.14.0
./libscript.sh use nodejs 22.14.0

# 3. Provision databases or servers natively
./libscript.sh install postgres 16
./libscript.sh start postgres

# 4. Choose your target OS substrate (Linux, FreeBSD, illumos, ReactOS, DOS, Unikernel, or RTOS) & bake
./libscript.sh config os --profile=linux/linux-minimal-headless-musl --export=custom.json
./libscript.sh package-as linux-distro --profile custom.json --format qcow2

# 5. Deploy workloads across Kubernetes, Mesos, or Nomad and bring up HA topologies
./libscript.sh workload submit workloads/payloads/web/openedx/payload.json --scheduler nomad
./libscript.sh constellation up workloads/constellations/postgres-ha/topology.json

# 6. Run automated QEMU headless verification
./tests/os_boot_test.sh build/disk.qcow2 60
```

---

## 📖 Documentation & Architecture Guides

- [ARCHITECTURE.md](ARCHITECTURE.md): Comprehensive 6-tier (T0-T5) + orthogonal-plane architectural
  breakdown and design principles.
- [WHAT_A_VERSION_MANAGER_SHOULD_LOOK_LIKE.md](WHAT_A_VERSION_MANAGER_SHOULD_LOOK_LIKE.md):
  Specification for native toolchain version isolation.
- [cli/commands/scaffold/README.md](cli/commands/scaffold/README.md) &
  [component-scaffold.schema.json](component-scaffold.schema.json): Interactive prompter and
  non-interactive JSON specification generator (`./libscript.sh scaffold`) for creating new
  component-package-managers.
- [USAGE.md](USAGE.md): Full CLI command reference, flags, and execution modes.
- [synthesis/README.md](synthesis/README.md),
  [synthesis/distro/README.md](synthesis/distro/README.md) &
  [synthesis/profiles/README.md](synthesis/profiles/README.md): `T2` + `T3` Kernel, Unikernel & RTOS
  OS Bakery guides and curated profile catalogs across Linux, FreeBSD, illumos, ReactOS, DOS,
  Unikernels, and RTOS firmware.
- [infrastructure/README.md](infrastructure/README.md) &
  [workloads/constellations/README.md](workloads/constellations/README.md): `T4` cluster substrates
  and `T5` multi-node stateful HA constellations, lease locking, and split-brain fencing.
- [workloads/README.md](workloads/README.md): `T5` declarative workload payloads, application
  stacks, and scheduler drivers (Kubernetes, Mesos/Marathon, Nomad, Slurm/Ray, XPK, MicroVM).
- [traits/README.md](traits/README.md): `Plane A` cross-cutting node traits (`storage`, `secrets`,
  `mesh`, `firewall`, `discovery`, `tls`, `ingress`, `logging`, `metrics`, `backup`, `maintenance`).
- [libscript-rest-api/README.md](libscript-rest-api/README.md): Native C HTTP REST API server daemon
  for programmatic LibScript orchestration.
- [PACKAGING_BRANDING_GUIDE.md](PACKAGING_BRANDING_GUIDE.md): Cross-platform installer branding,
  online/offline variants, and automated GUI screenshot verification.
- [LIVE_INSTALLER_GUIDE.md](LIVE_INSTALLER_GUIDE.md): Native GUI Live Installer and multiboot ISO
  architecture.
- [WINDOWS.md](WINDOWS.md) & [WINDOWS_MSI.md](WINDOWS_MSI.md): Native Windows
  Batch/PowerShell/MS-DOS (`dos32`) architecture, modular Windows Installer (`.msi`) generation, and
  zero-emulation binary porting architecture (`engine/common/win32/` & `engine/common/dos32/`).
- [MACOS_PKG_DMG.md](MACOS_PKG_DMG.md): Native & cross-OS macOS Flat Package (`.pkg`) and Apple Disk
  Image (`.dmg`) synthesis (`--online`, `--online-remote-pkgs`, `--offline`), receipt reference
  counting, UDIF SLA, and Gatekeeper notarization.
- [LINUX_DEB_RPM_APK.md](LINUX_DEB_RPM_APK.md): Native & cross-OS Debian (`.deb`), Red Hat (`.rpm`),
  and Alpine (`.apk`) binary package, multi-package suite, `<app>-meta` orchestrator, APT/DNF/APK
  repository (`repogen`), and air-gapped 4-subpackage offline architecture.
- [DOCKER_COMPOSE_GUIDE.md](DOCKER_COMPOSE_GUIDE.md): Dual-topology `Dockerfile` (`--monolithic`
  mega-`Dockerfile`) and `docker-compose.yml` (`--compose` multi-`Dockerfile`) synthesis with `ADD`
  download layer caching, official upstream OCI image reuse, and air-gapped `--offline` isolation.
- [CHOOSE_OFFICIAL_GUIDE.md](CHOOSE_OFFICIAL_GUIDE.md): Repo-wide `libscript` vs. `distro` variant
  selection, 8-level deterministic precedence, Docker Hub official runtime/datastore base image
  reuse, and per-OS official package manager & FHS lifecycle integration across macOS, Windows,
  Alpine, Debian/Ubuntu, Rocky, OmniOS, and FreeBSD (roadmap: [TODO_PLAN.md](TODO_PLAN.md)).
- [PAAS.md](PAAS.md): Universal PaaS orchestration, reverse proxy (`netctl`), and daemon
  supervision.
- [DEPENDENCIES.md](DEPENDENCIES.md): Dependency management and Tarjan SCC solver mechanics.
- [TEST.md](TEST.md), [VAGRANT.md](VAGRANT.md), [EXPERIMENTS.md](EXPERIMENTS.md) &
  [experiments/README.md](experiments/README.md): Multi-OS testing architecture, QEMU boot
  harnesses, Vagrant verification matrix, Open/Closed `experiments/` plugin suites, and cloud Bento
  experimentation runner.
- [ROADMAP.md](ROADMAP.md), [DOCS_ROADMAP.md](DOCS_ROADMAP.md), [CHANGELOG.md](CHANGELOG.md) &
  [IDEAS.md](IDEAS.md): Master development/documentation roadmaps, release history, and future
  research directions.
- [synthesis/msi/README.md](synthesis/msi/README.md),
  [synthesis/msi/ARCHITECTURE_LOGICAL_PROVISIONING.md](synthesis/msi/ARCHITECTURE_LOGICAL_PROVISIONING.md)
  & [synthesis/msi/ARCHITECTURE_MODULAR_MSI.md](synthesis/msi/ARCHITECTURE_MODULAR_MSI.md):
  Multi-format installer compilation, logical multi-tenant provisioning, and modular MSI chaining.
- [WHY.md](WHY.md), [DEVELOPING.md](DEVELOPING.md) & [AGENTS.md](AGENTS.md): Project philosophy,
  contributor guidelines, and agent engineering standards.

---

## 📜 License

Licensed under either of:

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or
  <https://apache.org/licenses/LICENSE-2.0>)
- MIT license ([LICENSE-MIT](LICENSE-MIT) or <https://opensource.org/licenses/MIT>)
- CC0 1.0 Universal ([LICENSE-CC0](LICENSE-CC0) or
  <https://creativecommons.org/publicdomain/zero/1.0/>)

at your option.

## Supported Components

Components are organized into LibScript's 6 strict compositional tiers (`T0`–`T5`) and orthogonal
cross-cutting planes (see [`ARCHITECTURE.md`](ARCHITECTURE.md)).

### T1: Atomic Userland & Daemon Recipes

| Component               | Category           | Linux (apk) | Linux (deb) | Linux (rpm) | Windows | SunOS | FreeBSD | macOS |
| ----------------------- | ------------------ | ----------- | ----------- | ----------- | ------- | ----- | ------- | ----- |
| `7zip`                  | `utilities`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `activemq`              | `message-brokers`  | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `android-sdk`           | `toolchains`       | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `ansible`               | `iac`              | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `ansible-galaxy`        | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `apache`                | `web-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `apk`                   | `package-managers` | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `apt`                   | `package-managers` | -           | ✅          | -           | -       | -     | -       | -     |
| `aqua`                  | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `aria2`                 | `utilities`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `arm-none-eabi-gcc`     | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `asdf`                  | `package-managers` | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `auto-win-msvc`         | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `autoconf`              | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `automake`              | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `awscli`                | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `azure-cli`             | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `bazel`                 | `toolchains`       | -           | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `bear`                  | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `bind9`                 | `networking`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `bomutils`              | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `bootstrap`             | `toolchains`       | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `brew`                  | `package-managers` | -           | -           | -           | -       | -     | -       | ✅    |
| `buck2`                 | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `buildah`               | `containers`       | ❓          | ❓          | ❓          | -       | -     | ❓      | -     |
| `bun`                   | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `bun-pm`                | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `bundler`               | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `busybox`               | `utilities`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `c`                     | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `cabal`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `caddy`                 | `web-servers`      | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `cargo`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `cargo-binstall`        | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `cargo-llvm-cov`        | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `cassandra`             | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `catch2`                | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `cc`                    | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `ccache`                | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `cdd-c`                 | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `ceph`                  | `storage-layers`   | ❓          | ❓          | ❓          | -       | ❓    | ❓      | -     |
| `certbot`               | `security`         | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `cgit`                  | `git-servers`      | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `choco`                 | `package-managers` | -           | -           | -           | ✅      | -     | -       | -     |
| `chrony`                | `networking`       | ✅          | ✅          | ✅          | -       | -     | ✅      | ✅    |
| `cilium`                | `schedulers`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `clang`                 | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `clickhouse`            | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `clojure`               | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `cloud-hypervisor`      | `virtualization`   | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `cmake`                 | `toolchains`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `cockroachdb`           | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `composer`              | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `conan`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `conda`                 | `package-managers` | -           | ✅          | ✅          | -       | -     | -       | ✅    |
| `consul`                | `schedulers`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `containerd`            | `containers`       | ❓          | ❓          | ❓          | ❓      | -     | ❓      | -     |
| `coredns`               | `networking`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `coremqtt`              | `message-brokers`  | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `couchdb`               | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `coursier`              | `toolchains`       | -           | ✅          | ✅          | -       | -     | -       | ✅    |
| `cpanm`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `cpp`                   | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `cri-o`                 | `containers`       | ❓          | ❓          | ❓          | -       | -     | ❓      | -     |
| `crowdsec`              | `security`         | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `crystal`               | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `csharp`                | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `csmith`                | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `curl`                  | `utilities`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `custom-cc`             | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `cygwin`                | `package-managers` | -           | -           | -           | ✅      | -     | -       | -     |
| `dart`                  | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `dash`                  | `utilities`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `deno`                  | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `deno-pm`               | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `dhcpcd`                | `networking`       | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `djgpp`                 | `toolchains`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `dnf`                   | `package-managers` | -           | -           | ✅          | -       | -     | -       | -     |
| `dnsmasq`               | `networking`       | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `docker`                | `containers`       | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `doxygen`               | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `dragonfly`             | `caches`           | ❓          | ❓          | ❓          | -       | -     | ❓      | ❓    |
| `dtc`                   | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `duckdb`                | `databases`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `edgcpp`                | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `elasticsearch`         | `search`           | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `elixir`                | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `emerge`                | `package-managers` | -           | -           | -           | -       | -     | -       | -     |
| `emscripten`            | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `envoy`                 | `web-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `eopkg`                 | `package-managers` | -           | -           | -           | -       | -     | -       | -     |
| `erlang`                | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `etcd`                  | `databases`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `exim`                  | `utilities`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `fail2ban`              | `security`         | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `fd`                    | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `ferretdb`              | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `ffmpeg`                | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `firebird`              | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `firecracker`           | `virtualization`   | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `firewalld`             | `networking`       | ❓          | ❓          | ❓          | -       | -     | -       | -     |
| `flatpak`               | `package-managers` | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `fluentbit`             | `logging`          | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `fmt`                   | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `fnm`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `forgejo`               | `git-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `fortran`               | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `freebsd-usr-bin`       | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `freertos-plus-tcp`     | `networking`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `frr`                   | `networking`       | ❓          | ❓          | ❓          | -       | -     | ❓      | -     |
| `fzf`                   | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `garage`                | `storage-layers`   | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `gawk`                  | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `gcc`                   | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `gcc-torture`           | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `gcp-cli`               | `toolchains`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `gcsfuse`               | `storage-layers`   | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `gem`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `gettext`               | `utilities`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `ghcup`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `git`                   | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `gitea`                 | `git-servers`      | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `gitlab`                | `git-servers`      | ✅          | ✅          | ✅          | ✅      | -     | ✅      | -     |
| `glassfish`             | `app-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `gleam`                 | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `glusterfs`             | `storage-layers`   | ❓          | ❓          | ❓          | -       | ❓    | ❓      | -     |
| `go`                    | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `go-pm`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `google-cloud-sdk`      | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `gradle`                | `toolchains`       | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `grafana`               | `logging`          | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `graphviz`              | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `groovy`                | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `guix`                  | `package-managers` | -           | ✅          | ✅          | -       | -     | -       | -     |
| `gunicorn`              | `app-servers`      | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `haproxy`               | `web-servers`      | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `haskell`               | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `hatch`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `hazelcast`             | `caches`           | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `helm`                  | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `helm-controller`       | `schedulers`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `hmailserver`           | `utilities`        | -           | -           | -           | ✅      | -     | -       | -     |
| `htop`                  | `utilities`        | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `httpd`                 | `web-servers`      | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `huggingface-cli`       | `toolchains`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `hyperfine`             | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `iis`                   | `web-servers`      | -           | -           | -           | ✅      | -     | -       | -     |
| `imagemagick`           | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `influxdb`              | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `java`                  | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `jboss`                 | `app-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `jetstream`             | `app-servers`      | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `jetty`                 | `app-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `jq`                    | `utilities`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `juicefs`               | `storage-layers`   | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `julia`                 | `package-managers` | -           | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `just`                  | `toolchains`       | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `k3s`                   | `schedulers`       | ❓          | ❓          | ❓          | -       | -     | -       | -     |
| `kafka`                 | `message-brokers`  | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `keepalived`            | `networking`       | ❓          | ❓          | ❓          | -       | -     | -       | -     |
| `keycloak`              | `security`         | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `keydb`                 | `caches`           | ❓          | ❓          | ❓          | -       | -     | ❓      | ❓    |
| `kotlin`                | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `krew`                  | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `kubeadm`               | `schedulers`       | ❓          | ❓          | ❓          | ❓      | -     | -       | -     |
| `kubectl`               | `schedulers`       | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `kubernetes-k0s`        | `schedulers`       | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `kvikdos`               | `toolchains`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `lcov`                  | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `lfs-toolchain`         | `toolchains`       | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `libarchive`            | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `libdmg-hfsplus`        | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `libtool`               | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `libtpu`                | `runtimes`         | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `libtpu-rs`             | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `libvirt`               | `virtualization`   | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `lighttpd`              | `web-servers`      | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `lima`                  | `virtualization`   | ❓          | ❓          | ❓          | -       | -     | ❓      | ❓    |
| `llvm`                  | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `lmdb`                  | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `loki`                  | `logging`          | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `lua`                   | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `luarocks`              | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `lxc`                   | `containers`       | ❓          | ❓          | ❓          | -       | -     | -       | -     |
| `lxd`                   | `containers`       | ❓          | ❓          | ❓          | ❓      | -     | -       | ❓    |
| `lynx`                  | `utilities`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `lz4`                   | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `macports`              | `package-managers` | -           | -           | -           | -       | -     | -       | ✅    |
| `make`                  | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `mamba`                 | `package-managers` | -           | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `marathon`              | `schedulers`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `mariadb`               | `databases`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `mas`                   | `package-managers` | -           | -           | -           | -       | -     | -       | ✅    |
| `maven`                 | `toolchains`       | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `maven-wrapper`         | `package-managers` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `meilisearch`           | `search`           | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `memcached`             | `caches`           | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `memtier-benchmark`     | `utilities`        | ❓          | ❓          | ❓          | ❓      | -     | ❓      | ❓    |
| `meson`                 | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `mesos`                 | `schedulers`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `micropython`           | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `minio`                 | `storage-layers`   | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `mise`                  | `package-managers` | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `mix`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `mongodb`               | `databases`        | -           | ✅          | ✅          | -       | -     | -       | ✅    |
| `mosquitto`             | `message-brokers`  | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `msbuild`               | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `msi-rs`                | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `msitools`              | `toolchains`       | ❓          | ❓          | ❓          | -       | -     | ❓      | ❓    |
| `mssql`                 | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `msvc`                  | `toolchains`       | -           | -           | -           | ✅      | -     | -       | -     |
| `msys2`                 | `package-managers` | -           | -           | -           | ✅      | -     | -       | -     |
| `multipass`             | `virtualization`   | ❓          | ❓          | ❓          | ❓      | -     | -       | ❓    |
| `mysql`                 | `databases`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `nasm`                  | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `nats`                  | `message-brokers`  | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `neo4j`                 | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `nginx`                 | `web-servers`      | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `nim`                   | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `nimble`                | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `ninja`                 | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `nix`                   | `package-managers` | -           | ✅          | ✅          | -       | -     | -       | -     |
| `nodeenv`               | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `nodejs`                | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `nodejs-server`         | `app-servers`      | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `nomad`                 | `schedulers`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `npm`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `nuget`                 | `package-managers` | -           | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `nvm`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `ocaml`                 | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `odin`                  | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `ollama`                | `app-servers`      | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `opam`                  | `package-managers` | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `openbao`               | `security`         | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `openocd`               | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `openresty`             | `web-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `opensearch`            | `search`           | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `opensearch-dashboards` | `search`           | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `openssh`               | `networking`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `openssl`               | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `openvpn`               | `networking`       | ✅          | ✅          | ✅          | ✅      | -     | ✅      | -     |
| `openwatcom`            | `toolchains`       | ❓          | ❓          | ❓          | ❓      | -     | ❓      | ❓    |
| `otel-collector`        | `logging`          | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `packer`                | `iac`              | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `pacman`                | `package-managers` | -           | -           | -           | -       | -     | -       | -     |
| `pandoc`                | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `paru`                  | `package-managers` | -           | -           | -           | -       | -     | -       | -     |
| `passenger`             | `app-servers`      | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `payara`                | `app-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `pdm`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `perl`                  | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `php`                   | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `php-fpm`               | `app-servers`      | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `pip`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `pipx`                  | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `pkg`                   | `package-managers` | -           | -           | -           | -       | -     | ✅      | -     |
| `pkgconfig`             | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `pkgsrc`                | `package-managers` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `pkgx`                  | `package-managers` | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `pm2`                   | `app-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `pnpm`                  | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `podman`                | `containers`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `poetry`                | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `porg`                  | `package-managers` | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `port`                  | `package-managers` | -           | -           | -           | -       | -     | ❓      | ❓    |
| `postgres`              | `databases`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `powershell`            | `utilities`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `prolog`                | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `prometheus`            | `logging`          | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `protobuf`              | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `psmux`                 | `utilities`        | -           | -           | -           | ✅      | -     | -       | -     |
| `pub`                   | `package-managers` | -           | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `pulsar`                | `message-brokers`  | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `pulumi`                | `iac`              | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `puma`                  | `app-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `pyenv`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `python`                | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `python-server`         | `app-servers`      | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `qemu`                  | `virtualization`   | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `qmake`                 | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `questdb`               | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `r`                     | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `rabbitmq`              | `message-brokers`  | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `racket`                | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `rancher`               | `schedulers`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `rapps`                 | `package-managers` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `rbenv`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `rebar3`                | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `redis`                 | `caches`           | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `redpanda`              | `message-brokers`  | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `renode`                | `virtualization`   | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `rethinkdb`             | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `ripgrep`               | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `riscv-none-elf-gcc`    | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `rocksdb`               | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `rosbe`                 | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `rsync`                 | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `ruby`                  | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `rust`                  | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `rust-server`           | `app-servers`      | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `rustup`                | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `rvm`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `rye`                   | `package-managers` | -           | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `sbt`                   | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `scala`                 | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `sccache`               | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `scheme`                | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `scons`                 | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `scoop`                 | `package-managers` | -           | -           | -           | ✅      | -     | -       | -     |
| `scylladb`              | `databases`        | ❓          | ❓          | ❓          | -       | -     | ❓      | -     |
| `sdkman`                | `package-managers` | ✅          | ✅          | ✅          | -       | -     | ✅      | ✅    |
| `seaweedfs`             | `storage-layers`   | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `sh`                    | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `shellcheck`            | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `skopeo`                | `containers`       | ❓          | ❓          | ❓          | -       | -     | ❓      | ❓    |
| `slurm`                 | `schedulers`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `snap`                  | `package-managers` | -           | ✅          | ✅          | -       | -     | -       | -     |
| `solr`                  | `search`           | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `sonic`                 | `search`           | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `spack`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `sqlite`                | `databases`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `sqlite-tools`          | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `stack`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `step-ca`               | `security`         | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `surrealdb`             | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `swift`                 | `languages`        | -           | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `swig`                  | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `swupd`                 | `package-managers` | -           | -           | -           | -       | -     | -       | -     |
| `systemd-networkd`      | `networking`       | -           | ✅          | ✅          | -       | -     | -       | -     |
| `tar`                   | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `tcc`                   | `languages`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `tcl`                   | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `tensorboard`           | `logging`          | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `terraform`             | `iac`              | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `texlive`               | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `tidb`                  | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `timescaledb`           | `databases`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `tmux`                  | `utilities`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `tofu`                  | `iac`              | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `tokei`                 | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `tomcat`                | `web-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `toybox`                | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `traefik`               | `web-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `tree`                  | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `triton`                | `app-servers`      | ❓          | ❓          | ❓          | ❓      | -     | -       | -     |
| `typesense`             | `search`           | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `ufw`                   | `networking`       | ❓          | ❓          | ❓          | -       | -     | -       | -     |
| `unicorn`               | `app-servers`      | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `unzip`                 | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `utils`                 | `git-servers`      | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `utm`                   | `virtualization`   | -           | -           | -           | -       | -     | -       | ❓    |
| `uv`                    | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `uvicorn`               | `app-servers`      | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `uwsgi`                 | `app-servers`      | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `vagrant`               | `iac`              | -           | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `vala`                  | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `valkey`                | `caches`           | ✅          | ✅          | ✅          | -       | -     | ✅      | ✅    |
| `varnish`               | `caches`           | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `vault`                 | `security`         | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `vcpkg`                 | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `vcpkg-tool`            | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `vcredist`              | `utilities`        | -           | -           | -           | ✅      | -     | -       | -     |
| `vector`                | `logging`          | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `vfox`                  | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `vim`                   | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `virtualbox`            | `virtualization`   | -           | -           | -           | ✅      | -     | -       | -     |
| `vlang`                 | `languages`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `vllm`                  | `app-servers`      | -           | -           | -           | -       | -     | -       | -     |
| `wait4x`                | `utilities`        | ✅          | ✅          | ✅          | ✅      | -     | -       | ✅    |
| `waitress`              | `app-servers`      | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `wamr`                  | `runtimes`         | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `wasmtime`              | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `west`                  | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `wget`                  | `utilities`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `wildfly`               | `app-servers`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `win-cmd-asm`           | `toolchains`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `win-cmd-rs`            | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `wine`                  | `virtualization`   | ❓          | ❓          | ❓          | -       | -     | ❓      | ❓    |
| `winget`                | `package-managers` | -           | -           | -           | ✅      | -     | -       | -     |
| `wireguard`             | `security`         | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `wix`                   | `toolchains`       | -           | -           | -           | ✅      | -     | -       | -     |
| `wsl`                   | `virtualization`   | -           | -           | -           | ❓      | -     | -       | -     |
| `xar`                   | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `xbps`                  | `package-managers` | -           | -           | -           | -       | -     | -       | -     |
| `xmake`                 | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `xorriso`               | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `xpk`                   | `toolchains`       | ✅          | ✅          | ✅          | -       | -     | -       | ✅    |
| `xz`                    | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `yarn`                  | `package-managers` | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `yarpgen`               | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `yasm`                  | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `yay`                   | `package-managers` | -           | -           | -           | -       | -     | -       | -     |
| `yq`                    | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `yum`                   | `package-managers` | ❓          | ❓          | ❓          | -       | -     | -       | -     |
| `zephyr-sdk`            | `toolchains`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `zeromq`                | `message-brokers`  | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `zfs`                   | `storage-layers`   | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `zig`                   | `languages`        | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `zip`                   | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `zlib`                  | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `zookeeper`             | `databases`        | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `zstd`                  | `utilities`        | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `zypper`                | `package-managers` | -           | -           | -           | -       | -     | -       | -     |

### T2: OS, Kernel & System Plumbing Recipes

| Component            | Category           | Linux (apk) | Linux (deb) | Linux (rpm) | Windows | SunOS | FreeBSD | macOS |
| -------------------- | ------------------ | ----------- | ----------- | ----------- | ------- | ----- | ------- | ----- |
| `alsa-lib`           | `audio`            | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `alsa-ucm-conf`      | `audio`            | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `alsa-utils`         | `audio`            | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `btrfs-progs`        | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `coreutils`          | `base-system`      | ✅          | ✅          | ✅          | -       | -     | ✅      | ✅    |
| `dbus`               | `base-system`      | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `dinit`              | `init-systems`     | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `doas`               | `base-system`      | ✅          | ✅          | -           | -       | -     | ✅      | -     |
| `dos-pktdrv`         | `networking`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `dosfstools`         | `base-system`      | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `e2fsprogs`          | `base-system`      | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `eudev`              | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `freedos`            | `kernel`           | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `freertos`           | `kernel`           | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `gdm`                | `display-managers` | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `glibc`              | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `gnome`              | `desktops`         | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `greetd`             | `display-managers` | ✅          | ✅          | -           | -       | -     | -       | -     |
| `grub`               | `bootloaders`      | ✅          | ❓          | ❓          | -       | ❓    | ❓      | -     |
| `hyprland`           | `desktops`         | ✅          | -           | -           | -       | -     | ✅      | -     |
| `i3`                 | `desktops`         | ❓          | ❓          | ❓          | -       | ❓    | ❓      | -     |
| `initramfs`          | `kernel`           | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `intel-media-driver` | `graphics`         | -           | -           | -           | -       | -     | -       | -     |
| `iptables`           | `networking`       | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `iwd`                | `networking`       | ✅          | ✅          | -           | -       | -     | -       | -     |
| `jack`               | `audio`            | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `kde-plasma-6`       | `desktops`         | ✅          | ✅          | -           | -       | -     | ✅      | -     |
| `kmod`               | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `labwc`              | `desktops`         | ✅          | ✅          | -           | -       | -     | ✅      | -     |
| `launchd`            | `init-systems`     | -           | -           | -           | -       | -     | -       | ❓    |
| `lfs-base`           | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `lfs-temp-tools`     | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `libdrm`             | `graphics`         | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `libseat`            | `display-servers`  | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `libva`              | `graphics`         | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `libvdpau`           | `graphics`         | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `libxkbcommon`       | `display-servers`  | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `lightdm`            | `display-managers` | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `limine`             | `bootloaders`      | ✅          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `linux`              | `kernel`           | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `littlefs`           | `storage-layers`   | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `locales`            | `base-system`      | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `lxqt`               | `desktops`         | ✅          | ✅          | -           | -       | -     | ✅      | -     |
| `ly`                 | `display-managers` | ❓          | ❓          | ❓          | -       | -     | ❓      | -     |
| `mate`               | `desktops`         | ❓          | ❓          | ❓          | -       | ❓    | ❓      | -     |
| `mcuboot`            | `bootloaders`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `mesa`               | `graphics`         | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `mirage`             | `unikernels`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `msdos`              | `kernel`           | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `musl`               | `base-system`      | ✅          | ✅          | -           | -       | -     | -       | -     |
| `nanos`              | `unikernels`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `netctl`             | `networking`       | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `networkmanager`     | `networking`       | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `nftables`           | `networking`       | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `nssm`               | `init-systems`     | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `ntp`                | `base-system`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `nvidia`             | `graphics`         | -           | ✅          | ✅          | -       | -     | -       | -     |
| `openbox`            | `desktops`         | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `openrc`             | `init-systems`     | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `osv`                | `unikernels`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `pam`                | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `pf`                 | `networking`       | -           | -           | -           | -       | -     | ✅      | ✅    |
| `pipewire`           | `audio`            | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `pulseaudio`         | `audio`            | ✅          | ✅          | ✅          | ✅      | -     | ✅      | ✅    |
| `refind`             | `bootloaders`      | ✅          | ❓          | ❓          | -       | -     | ❓      | ❓    |
| `rumprun`            | `unikernels`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `runit`              | `init-systems`     | ✅          | ✅          | ✅          | -       | -     | ✅      | ✅    |
| `s6`                 | `init-systems`     | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `sddm`               | `display-managers` | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `seatd`              | `display-servers`  | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `shadow`             | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `smf`                | `init-systems`     | -           | -           | -           | -       | ❓    | -       | -     |
| `sndio`              | `audio`            | ❓          | ❓          | ❓          | -       | ❓    | ❓      | -     |
| `solo5`              | `unikernels`       | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `sudo`               | `base-system`      | ✅          | ✅          | ✅          | -       | ✅    | ✅      | ✅    |
| `supervisord`        | `init-systems`     | ❓          | ❓          | ❓          | -       | ❓    | ❓      | ❓    |
| `sway`               | `desktops`         | ✅          | ✅          | -           | -       | -     | ✅      | -     |
| `sysctl`             | `base-system`      | ❓          | ❓          | ❓          | -       | -     | ❓      | ❓    |
| `systemd`            | `init-systems`     | -           | ✅          | ✅          | -       | -     | -       | -     |
| `systemd-boot`       | `bootloaders`      | ✅          | ❓          | ❓          | -       | -     | -       | -     |
| `sysvinit`           | `init-systems`     | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `tailscale`          | `networking`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `tzdata`             | `base-system`      | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `unikraft`           | `unikernels`       | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `util-linux`         | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `vulkan-loader`      | `graphics`         | ✅          | ✅          | ✅          | ✅      | -     | ✅      | -     |
| `wayland`            | `display-servers`  | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `wayland-protocols`  | `display-servers`  | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `weston`             | `desktops`         | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `windows-scm`        | `init-systems`     | -           | -           | -           | ❓      | -     | -       | -     |
| `wireplumber`        | `audio`            | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `wlroots`            | `display-servers`  | ✅          | ✅          | -           | -       | -     | ✅      | -     |
| `wpa_supplicant`     | `networking`       | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `xfce4`              | `desktops`         | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `xfsprogs`           | `base-system`      | ✅          | ✅          | ✅          | -       | -     | -       | -     |
| `xorg-server`        | `display-servers`  | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `xwayland`           | `display-servers`  | ✅          | ✅          | ✅          | -       | -     | ✅      | -     |
| `zephyr`             | `kernel`           | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |

### T3: Image, OS & Artifact Synthesis

| Component                       | Category  | Linux (apk) | Linux (deb) | Linux (rpm) | Windows | SunOS | FreeBSD | macOS |
| ------------------------------- | --------- | ----------- | ----------- | ----------- | ------- | ----- | ------- | ----- |
| `synthesis/disk/provision_disk` | `disk`    | ✅          | ❓          | ❓          | -       | ✅    | ✅      | ✅    |
| `synthesis/distro/bento`        | `distro`  | ❓          | ❓          | ❓          | ❓      | -     | ❓      | ❓    |
| `synthesis/distro/dos`          | `distro`  | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `synthesis/distro/freebsd`      | `distro`  | ✅          | ❓          | ❓          | -       | -     | ✅      | -     |
| `synthesis/distro/illumos`      | `distro`  | ✅          | ❓          | ❓          | -       | ✅    | ✅      | -     |
| `synthesis/distro/linux`        | `distro`  | ✅          | ❓          | ❓          | -       | -     | -       | -     |
| `synthesis/distro/reactos`      | `distro`  | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `synthesis/repogen`             | `repogen` | ✅          | ❓          | ❓          | -       | -     | -       | -     |
| `synthesis/vfs/runner`          | `vfs`     | ✅          | ❓          | ❓          | -       | -     | -       | -     |
| `synthesis/vfs/sysroot`         | `vfs`     | ❓          | ❓          | ❓          | -       | -     | -       | -     |

### T4: Infrastructure Providers & Cluster Substrates

| Component                                   | Category    | Linux (apk) | Linux (deb) | Linux (rpm) | Windows | SunOS | FreeBSD | macOS |
| ------------------------------------------- | ----------- | ----------- | ----------- | ----------- | ------- | ----- | ------- | ----- |
| `infrastructure/clusters/gke-tpu-cluster`   | `clusters`  | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/clusters/k0s-ha`            | `clusters`  | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/clusters/k8s-marathon-paas` | `clusters`  | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/clusters/kubernetes-thw`    | `clusters`  | ✅          | ❓          | ❓          | -       | -     | -       | ✅    |
| `infrastructure/clusters/mesos-marathon-ha` | `clusters`  | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/aws`              | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/azure`            | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/digitalocean`     | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/gcp`              | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/gcp-filestore`    | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/gcp-gpu-vm`       | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/gcp-tpu-vm`       | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/hetzner`          | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/linode`           | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/providers/oci`              | `providers` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `infrastructure/providers/ovh`              | `providers` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `infrastructure/providers/proxmox`          | `providers` | ✅          | ❓          | ❓          | -       | -     | -       | -     |
| `infrastructure/providers/vultr`            | `providers` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/resources/cdn`              | `resources` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/resources/cert`             | `resources` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/resources/cloudinit`        | `resources` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/resources/core`             | `resources` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/resources/image-import`     | `resources` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `infrastructure/resources/storage`          | `resources` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `infrastructure/resources/volume`           | `resources` | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |

### T5: Declarative Workloads, Application Stacks & Stateful Constellations

| Component                                         | Category         | Linux (apk) | Linux (deb) | Linux (rpm) | Windows | SunOS | FreeBSD | macOS |
| ------------------------------------------------- | ---------------- | ----------- | ----------- | ----------- | ------- | ----- | ------- | ----- |
| `workloads/ai/inference-router`                   | `ai`             | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `workloads/ai/tpu-trainer`                        | `ai`             | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `workloads/apps/celery`                           | `apps`           | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `workloads/apps/drupal`                           | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/firecrawl`                        | `apps`           | ✅          | ❓          | ❓          | -       | -     | ✅      | ✅    |
| `workloads/apps/joomla`                           | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/jupyterhub`                       | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/magento`                          | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/nextcloud`                        | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/odoo`                             | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/openedx`                          | `apps`           | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/apps/phpbb`                            | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/prestashop`                       | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/serve-actix-diesel-auth-scaffold` | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/woocommerce`                      | `apps`           | ✅          | ❓          | ❓          | ✅      | -     | ✅      | ✅    |
| `workloads/apps/wordpress`                        | `apps`           | ✅          | ❓          | ❓          | ✅      | ✅    | ✅      | ✅    |
| `workloads/constellations/iot-mqtt-edge-pod`      | `constellations` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `workloads/constellations/minio-distributed`      | `constellations` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/constellations/openedx-ha`             | `constellations` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/constellations/openedx-unikernel-pod`  | `constellations` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `workloads/constellations/postgres-ha`            | `constellations` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/constellations/redis-cluster`          | `constellations` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/constellations/unikernel_pod`          | `constellations` | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `workloads/constellations/valkey-cluster`         | `constellations` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/schedulers/kubernetes`                 | `schedulers`     | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/schedulers/mesos`                      | `schedulers`     | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/schedulers/microvm`                    | `schedulers`     | ✅          | ✅          | ✅          | -       | ✅    | ✅      | ✅    |
| `workloads/schedulers/native`                     | `schedulers`     | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/schedulers/nomad`                      | `schedulers`     | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/schedulers/rtos_firmware`              | `schedulers`     | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `workloads/schedulers/slurm_ray`                  | `schedulers`     | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `workloads/schedulers/tpu_vm`                     | `schedulers`     | ❓          | ❓          | ❓          | ❓      | ❓    | ❓      | ❓    |
| `workloads/schedulers/xpk`                        | `schedulers`     | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |

### Plane A (Traits): Unified Cross-Cutting Node Traits

| Component            | Category | Linux (apk) | Linux (deb) | Linux (rpm) | Windows | SunOS | FreeBSD | macOS |
| -------------------- | -------- | ----------- | ----------- | ----------- | ------- | ----- | ------- | ----- |
| `traits/backup`      | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/discovery`   | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/firewall`    | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/ingress`     | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/logging`     | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/maintenance` | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/mesh`        | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/metrics`     | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/secrets`     | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/storage`     | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
| `traits/tls`         | `traits` | ✅          | ✅          | ✅          | ✅      | ✅    | ✅      | ✅    |
