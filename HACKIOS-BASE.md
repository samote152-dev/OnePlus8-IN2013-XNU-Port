# HackiOS integration — OnePlus 8 IN2013 / iOS 16.5

## Purpose

Prepare one complete, reproducible candidate for the OnePlus 8 standard model before any hardware boot. The existing `main` branch and `integration/unixnu-kebab-reference` branch are preserved. This branch is an isolated staging branch.

## Pinned source examined

- Device port: [dekefake/hackios-op8pro](https://github.com/dekefake/hackios-op8pro), branch `instantnoodlep`, inspected head `37f3812923fa29e1fe470f15a6abc0fe1bfdbc03`.
- Its device documentation identifies the standard OnePlus 8 as `instantnoodle`, Snapdragon 865 / SM8250 / kona, with a documented iOS 16.5 userland and SpringBoard bring-up.
- Its standard OnePlus 8 profile is documented for IN2010. IN2013-specific identity, DTB and firmware must be checked against this phone before any hardware candidate is approved. Do not assume that an IN2010 image can be flashed to IN2013.
- The upstream repository's current `common/setup.sh` expects a companion userland checkout at `oosexgang/hackios-xnu-userland`.

## Source integration blocker (must be resolved before building)

The companion repository `oosexgang/hackios-xnu-userland` is now only a pointer. Its README says the userland moved into `oosexgang/hakios-xnu-kernel`. That repository's current `common` branch is a newer Darwin 26/27 project, not the iOS 16.5 source expected by this port.

The `legacy-hackios` branch of that repository retains a monolithic iOS 16.5-era source tree (including `userland/`), but it is an older POCO X5 Pro / `redwood` baseline and does not itself provide the newer `instantnoodle` port. It has not been proven drop-in compatible with the current OnePlus 8 fork.

Therefore, do **not** run `common/setup.sh`, `common/build.sh`, or claim a completed candidate until the correct iOS 16.5 userland source is pinned and reconciled with the `instantnoodle` kernel/loader. Do not silently substitute the Darwin 26/27 tree or mix arbitrary commits.

## Validation gate before a phone

1. Pin a compatible iOS 16.5 userland commit and record its SHA.
2. Verify the OnePlus 8 `instantnoodle` profile against the IN2013 model, its device tree, boot firmware and partition layout.
3. Build the kernel, loader, UEFI boot image and iOS 16.5 root/system images from the pinned sources.
4. Run static checks and host tests.
5. Run the complete QEMU path; retain logs and artifacts.
6. Only if all previous gates pass, prepare one RAM-only `fastboot boot` test. No `fastboot flash`, no `userdata` write, no partition changes.

## Data safety

The upstream installed configuration for the standard OnePlus 8 uses `userdata` for the iOS volume and does not preserve Android in that installed layout. This project will not write to `userdata` or any phone partition. A later RAM test must be confirmed as non-writing from the exact commands and generated image before it is proposed.

## Existing experimental work

The former XNU/shim build remains available in the preserved original branches, including the successful compile/package run previously recorded. That result is not a full iOS boot and is not used as proof that the HackiOS candidate is complete.
