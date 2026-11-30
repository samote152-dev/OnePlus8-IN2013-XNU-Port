# HackiOS integration — OnePlus 8 IN2013 / iOS 16.5

## Purpose

Prepare one complete, reproducible candidate for the OnePlus 8 IN2013 before any hardware boot. This is an isolated staging branch. The existing `main` branch and `integration/unixnu-kebab-reference` branch are preserved.

## Pinned source candidates

### Device implementation

- Repository: [dekefake/hackios-op8pro](https://github.com/dekefake/hackios-op8pro)
- Branch: `instantnoodlep`
- Inspected head: `37f3812923fa29e1fe470f15a6abc0fe1bfdbc03`
- The branch documents the standard OnePlus 8 as `instantnoodle`, Snapdragon 865 / SM8250 / kona, and iOS 16.5 userland with a SpringBoard bring-up.
- The standard-device document identifies IN2010. The target here is IN2013. Its device identity, live DTB, UEFI device match, firmware and partition assumptions must be checked before a hardware candidate is approved. Do not treat an IN2010 test as proof for this IN2013.

### iOS 16.5 userland candidate

- The device repository's `common/setup.sh` points to `oosexgang/hackios-xnu-userland`, which is now an empty pointer repository.
- The pointer README says the userland moved to `oosexgang/hakios-xnu-kernel`.
- That repository's current `common` branch is a newer Darwin 26/27 project and is **not** the iOS 16.5 userland expected by this device port.
- Its `legacy-hackios` branch at `88513176b1e96ecf0b764cd62c6f4e6ac71345e3` retains the monolithic iOS 16.5-era tree, including `userland/`, `sysimage/`, APFS image tools and QEMU scripts. Its README identifies XNU `8796.121.2` and iOS 16.5.
- That legacy branch is a POCO X5 Pro / `redwood` baseline, not the current OnePlus 8 branch. It is the only located 16.5-era userland source candidate, but it has **not** been proven drop-in compatible with the newer `instantnoodle` kernel/loader.

## Current integration status

The matching pieces exist, but they are not yet a single tested source tree:

| Component | Candidate source | Status |
|---|---|---|
| OnePlus 8 kernel, loader, UEFI and board support | `dekefake/hackios-op8pro@instantnoodlep` | Device-specific source found |
| iOS 16.5 userland and IPSW extraction | `oosexgang/hakios-xnu-kernel@legacy-hackios` | Older source found; compatibility not yet proven |
| Current Darwin 26/27 userland | `oosexgang/hakios-xnu-kernel@common` | Rejected for this iOS 16.5 target |
| Existing IN2013 XNU/shim experiment | This repository's preserved branches and archived build artifacts | Useful reference only; not a complete iOS candidate |

The local archive `OnePlus8-IN2013-XNU-Port.zip` contains the previous XNU/shim project, IN2013 device tree/profile and the old CI workflow. Its accompanying build-181 test archive contains a kernel, ADT, shim and XNU payload, but its own README says it is not a flashable image and does not claim a device boot. These files do not contain the iOS root/system images required for SpringBoard.

## Required integration work — before any build is labelled valid

1. Reconcile the legacy `userland/` and `sysimage/` scripts with the current `instantnoodle` build/run scripts. Record every path or API adaptation; do not copy the whole legacy tree over the newer device repository.
2. Pin both source SHAs and add an automated check that rejects a moving branch or the Darwin 26/27 tree.
3. Confirm the IN2013 identity, Device Tree, UEFI profile, vendor firmware inputs and boot-argument set against the exact phone revision.
4. Build the iOS 16.5 root/system images, kernel, loader and UEFI image from the pinned, reconciled sources.
5. Run static checks, host tests and the full QEMU boot. Preserve logs, image hashes and artifacts.
6. Only after all earlier gates pass, prepare one RAM-only `fastboot boot` candidate for IN2013. No `fastboot flash`, no `userdata` writes and no partition changes.

Do **not** run the upstream `common/setup.sh` unchanged yet: its companion userland URL currently resolves to the empty pointer repository. Do not silently substitute the Darwin 26/27 tree or claim that the legacy userland is compatible before the build/QEMU evidence exists.

## Data safety

The upstream installed configuration for the standard OnePlus 8 uses `userdata` for the iOS volume and does not preserve Android in that installed layout. This project will not write to `userdata` or any phone partition. A later RAM test must be checked against the exact generated image and commands to prove that no persistent partition write occurs.

## Existing experimental work

The former XNU/shim build remains available in the preserved original branches, including the successful compile/package run previously recorded. That result is not a full iOS boot and is not evidence that the HackiOS candidate is complete.
