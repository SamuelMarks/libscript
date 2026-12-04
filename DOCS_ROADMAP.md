# Documentation Roadmap

This document outlines completed documentation milestones and upcoming documentation initiatives for
LibScript, maintaining 100% static documentation coverage (`devtools/audit/doc_coverage.sh`).

## Completed Documentation Deliverables

- [x] **100% Static Doc Coverage & Automated Schema Synchronization:** All component `README.md`
      files dynamically inherit variable tables from `vars.schema.json` and `base_vars.schema.json`,
      verified via `devtools/docs-gen/` and `devtools/audit/doc_coverage.{sh,cmd}`.
- [x] **Dynamic Platform Compatibility Matrices:** Automated OS/package-manager support tables
      across all 577+ documented components and 600+ subsystems
      (`devtools/docs-gen/generate_markdown_docs.*`, `experiments/os-component-matrix/`, and
      `tests/update_results.*`).
- [x] **Packaging, Unikernel Constellation & Cloud Marketplace Guides:** Documented `package-as`
      installer targets, UEFI/GPT cloud-boot unikernels, compliance-gated `publish-marketplace`
      workflows (`infrastructure/marketplace/marketplace-offer.schema.json`), online/offline
      air-gapped variants, and modular WiX/MSI + macOS `.pkg`/`.dmg` + Linux `.deb`/`.rpm`/`.apk`
      meta-package chaining in [PACKAGING_BRANDING_GUIDE.md](PACKAGING_BRANDING_GUIDE.md),
      [PAAS.md](PAAS.md), [WINDOWS_MSI.md](WINDOWS_MSI.md), [MACOS_PKG_DMG.md](MACOS_PKG_DMG.md),
      [LINUX_DEB_RPM_APK.md](LINUX_DEB_RPM_APK.md),
      [DOCKER_COMPOSE_GUIDE.md](DOCKER_COMPOSE_GUIDE.md), and [WINDOWS.md](WINDOWS.md).
- [x] **ReactOS, FreeDOS & MIT MS-DOS Synthesis & Native Windows/DOS Porting Specifications:**
      Documented modular ReactOS (`i686`/`x86_64`) synthesis
      (`synthesis/schemas/execution-plan.reactos.schema.json`), rootless FreeDOS (`1.3`/`1.4`) and
      MIT MS-DOS (`1.25`/`2.0`/`4.00`) synthesis
      (`synthesis/schemas/execution-plan.dos.schema.json`, `synthesis/distro/dos/`,
      `synthesis/profiles/dos/`), quad-boot `msi-rs` live media, and the zero-emulation Windows PE &
      MS-DOS (`dos32`/`dos16`) binary porting architecture in [WINDOWS.md](WINDOWS.md),
      [DEPENDENCIES.md](DEPENDENCIES.md), and [LIVE_INSTALLER_GUIDE.md](LIVE_INSTALLER_GUIDE.md).
- [x] **Six-Tier (`T0`–`T5`) & Orthogonal Planes Architecture Guides:** Unified documentation across
      `engine/` (`T0`), `_lib/` (`T1`/`T2`), `synthesis/` (`T3`), `infrastructure/` (`T4`),
      `workloads/` (`T5`), `traits/` (`Plane A`), and `experiments/` + `libscript-rest-api/`
      (`Plane B`) in [ARCHITECTURE.md](ARCHITECTURE.md) and [README.md](README.md).
- [x] **Universal Live Installer Operator Guide:** Documented the `msi-rs` live multiboot installer,
      partitioning canvas, and multi-OS co-installation in
      [LIVE_INSTALLER_GUIDE.md](LIVE_INSTALLER_GUIDE.md).
- [x] **C11 REST API & OpenAPI 3.2.0 Documentation:** Documented the native C11 HTTP daemon
      (`c-rest-framework`) and OpenAPI 3.2.0 contract (`libscript-rest-api/openapi.yaml`, including
      `/v1/recipes`, `/v1/synthesis`, `/v1/infrastructure`, `/v1/workloads`, `/v1/traits`, and
      `/v1/experiments`) in [libscript-rest-api/README.md](libscript-rest-api/README.md),
      [libscript-rest-api/ARCHITECTURE.md](libscript-rest-api/ARCHITECTURE.md), and
      [libscript-rest-api/USAGE.md](libscript-rest-api/USAGE.md).
- [x] **Multi-Node Schedulers, Cluster Substrates, Constellations, Traits, RTOS & Open/Closed
      Experimentation:** Documented `T4` cluster substrates
      ([infrastructure/README.md](infrastructure/README.md)), `T5` stateful HA & unikernel
      constellations ([workloads/constellations/README.md](workloads/constellations/README.md)),
      `T5` scheduler drivers including `tpu_vm` and `rtos_firmware`
      ([workloads/README.md](workloads/README.md)), `Plane A` cross-cutting traits including 4-role
      GCS ML storage ([traits/README.md](traits/README.md)), and the `Plane B`
      `experiments/<suite-id>/` empirical plugin architecture ([EXPERIMENTS.md](EXPERIMENTS.md),
      [experiments/README.md](experiments/README.md)).
- [x] **Procedural HTML Documentation Generator:** Implemented static HTML portal synthesis in
      `devtools/generate_html_docs.{sh,cmd,ps1}` and `docs-web-template/`.
- [x] **Official Base Image & Distribution-Maintained Variant Reuse Guide:** Documented the
      `libscript` vs. `distro` taxonomy, 8-level deterministic precedence, Docker Hub official base
      image reuse, and 7-OS FHS/service/packaging integration in
      [CHOOSE_OFFICIAL_GUIDE.md](CHOOSE_OFFICIAL_GUIDE.md) and [TODO_PLAN.md](TODO_PLAN.md).

## Active & Future Objectives

1. **Hosted Searchable Documentation Portal:** Extend `devtools/generate_html_docs.{sh,cmd}` with
   client-side search indexing across all `498` atomic `T1`/`T2` recipes, `T3`–`T5` synthesis,
   infrastructure, and workload subsystems, JSON schemas, and OpenAPI 3.2.0 endpoints.
2. **illumos, FreeBSD & ReactOS Deep-Dive Internals:** Add dedicated architecture walkthroughs for
   ZFS boot environments (`beadm`), SMF service manifests, FreeBSD `MAKEOBJDIRPREFIX` world
   cross-builds, and ReactOS RosBE / FreeLoader internals.
3. **Configuration Management Interoperability:** Document patterns for invoking LibScript recipes
   from existing Ansible, Chef, Puppet, or Terraform workflows during incremental migrations.
4. **End-to-End HA & AI Cookbooks:** Expand step-by-step runbooks around
   `workloads/constellations/openedx-ha/`, `workloads/constellations/postgres-ha/`,
   `infrastructure/clusters/gke-tpu-cluster/`, and `workloads/payloads/ai/*` (distributed XPK
   training, `vLLM`, and `JetStream` serving).
