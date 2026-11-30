# HackiOS source lock — OnePlus 8 IN2013 / iOS 16.5

**Status: source-audit staging only. No build or device test has been run from this branch yet.**

This branch is deliberately separate from `main` and `integration/unixnu-kebab-reference`. It does not replace either branch and does not contain a flash/install operation.

## Target

- Phone: OnePlus 8, model IN2013
- Board codename: `instantnoodle` (not `instantnoodlep`, which is the Pro)
- SoC: Qualcomm SM8250 / Snapdragon 865
- iOS user space: 16.5, build 20F66
- Kernel family: XNU 8796.121.2 / Darwin 22.5.0

The upstream OnePlus 8 device note is titled IN2010. Before any hardware test, confirm the exact IN2013 live device tree and board facts against this phone; do not assume that every regional SKU or partition map is interchangeable.

## Pinned public source revisions

### OnePlus 8 device implementation

Repository: [dekefake/hackios-op8pro](https://github.com/dekefake/hackios-op8pro)

- Branch: `instantnoodlep`
- Pinned commit: `37f3812923fa29e1fe470f15a6abc0fe1bfdbc03`
- Use: OnePlus 8 / `instantnoodle` device profile, UEFI/loader platform, XNU board drivers and OnePlus-specific documentation.
- Do not use the `instantnoodlep` Pro hardware profile for this IN2013 device.

### iOS 16.5 userland and image tooling

Repository: [oosexgang/hakios-xnu-kernel](https://github.com/oosexgang/hakios-xnu-kernel)

- Branch: `main`
- Pinned commit: `63fc2b4633bac3af8e57dadab9f5a8d4cb940438`
- Use: `userland/`, `sysimage/`, `prebuilt/userland/`, and missing userland build tools.
- This revision identifies XNU `8796.121.2`, uses the iPhoneOS 16.5 SDK and selects the iOS 16.5 / 20F66 iPhone X image layout.
- Do **not** use the repository's `common` branch for this project: that branch has moved to Darwin 26/27 and is a different target.

### Upstream XNU patch metadata correction

The pinned OnePlus fork revision contains one malformed hunk header in `xnu/hackios.patch`, in the `bsd/conf/files` change: the hunk body has 6 old lines and 57 new lines, while the header declares 55 new lines. GNU `git apply` rejects the patch as corrupt at that hunk.

The workspace preparation script changes only the temporary copy's hunk count from `+55` to `+57`, then verifies that every hunk in the patch has matching old/new line counts. No source-code line is changed, and the upstream public repository remains untouched.

### Clean-build bootstrap order correction

The upstream OnePlus `common/build.sh` originally called `xnu/apply.sh` before `xnu-deps/setup.sh`. On a clean runner, `xnu/apply.sh` calls `xnu/hfs-stage.sh`, which needs `TargetConditionals.h` from the SDK overlay that only dependency stage 1 creates. The local workspace preparation script now orders these operations as:

1. `xnu-deps/setup.sh --stage1` (creates the iOS 16.5 XNU SDK overlay and host tools)
2. `xnu/apply.sh` (applies XNU and stages HFS+)
3. `xnu-deps/setup.sh --stage2` (exports XNU headers and builds the kernel support libraries)

This changes only the assembled temporary workspace's `common/build.sh`; the upstream source repository remains untouched.

## Why the source assembly is needed

The OnePlus 8 fork's `common/setup.sh` defaults to `oosexgang/hackios-xnu-userland`. That repository is now only a “Moved” pointer and no longer provides the source tree. The fork's userland files are therefore not present in its checked-out tree.

The official HakiOS `main` revision above contains the full iOS 16.5 `userland/` and `sysimage/` trees. Its layout differs slightly from the OnePlus fork's helper scripts:

- HakiOS `userland/build.sh` reads its extracted Apple files from `../sysimage`.
- The OnePlus fork's `common/build.sh` checks for `ios165/rootfs`.

The preparation script in this branch keeps the OnePlus fork's device/kernel files, imports only the missing userland/image/tooling paths from the pinned HakiOS revision, and creates a **local, untracked** `ios165 -> sysimage` compatibility link. It does not overwrite existing OnePlus-specific files. It does not merge the two XNU trees.

The official `sysimage/unpack.sh` expects the owner to supply the matching iOS 16.5 20F66 IPSW; it does not download Apple's image. Do not commit the IPSW, extracted iOS files, phone firmware, device-specific identifiers, or backups to Git.

### Linux build toolchain for the source build workflow

- Theos source commit: `8167f59de02fd32cf45b16bfcb1330dfa5c9974c`
- Linux x86_64 iOS toolchain archive: `iOSToolchain-x86_64.tar.xz`, release tag `test-210562a` from `L1ghtmann/llvm-project`
- Theos SDK repository commit: `0222fd5413cf4b9af096f37b4621afa2688572f7`
- SDK selected: `iPhoneOS16.5.sdk`

The automated build installs these components directly. It intentionally bypasses Theos' distro package installer because the GitHub Actions Ubuntu 26.04 image no longer offers the package name `libxml2` expected by that installer; `libxml2-dev` is already provided by the runner.

## Validation order

1. Assemble the two pinned source revisions in a fresh temporary workspace.
2. Run static checks on the imported scripts and verify the device profile / XNU / iOS build identities.
3. Build the kernel and loader.
4. Supply the matching 20F66 IPSW locally, unpack it, and build the APFS images.
5. Run the full iOS userland in QEMU and inspect its logs/artifacts.
6. Only after all of that succeeds, consider one RAM-only test on the IN2013.

A RAM-only test must use the normal `root.apfs` + `system.apfs` path in `common/run.sh instantnoodle`: the root image is carried in the loader payload and the system image is uploaded to RAM. The intended order is `common/build.sh instantnoodle`, then `common/run.sh qemu-virt 1200`, and only after QEMU passes, `common/run.sh instantnoodle 900`. `common/run.sh` enters the loader with `xl`, uploads the system image with `xl ramdisk`, and returns to Android after `xl reboot` or a power reset.

**Do not use the alternate `FLASHBOOT=1` / `ufs=2 root_apfs=ufs_darwin` recipe** from the device note for this first test: that route uses the iOS root volume on `userdata` and assumes it has already been installed there. Also do not run `common/hackios install`, `common/flash/install-xl.sh`, `tools/store-image.py`, `fastboot flash userdata`, or any other persistent install/write command. The first IN2013 test is intended to be RAM-only, with no partition writes.

## Current limits

- The exact public OnePlus 8 kernel/device source and a complete public iOS 16.5 userland source are available, but their source trees have not yet been assembled and built together.
- The later OnePlus fork documentation lists some newer userland features whose corresponding public userland revision is not yet verified. The first acceptance goal is a reproducible iOS 16.5 boot to SpringBoard, not every optional feature in that later status table.
- No GitHub Actions build, QEMU boot, or phone boot has been performed from this staging branch yet.
