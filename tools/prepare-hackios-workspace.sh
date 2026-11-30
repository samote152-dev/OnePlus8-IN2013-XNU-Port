#!/usr/bin/env bash
# Assemble a fresh, RAM-test-only HackiOS workspace for the OnePlus 8.
#
# The OnePlus fork and the public iOS 16.5 userland live in different repositories.
# This script pins both revisions, overlays only userland/image/tooling paths, and
# never overwrites the OnePlus fork's XNU, UEFI, loader, or board files.
#
# Usage:
#   bash tools/prepare-hackios-workspace.sh [empty-destination-directory]
#
# Requirements: git, rsync, bash, python3. The matching iOS 16.5 20F66 IPSW is
# supplied separately by the owner and is NOT downloaded or copied by this script.

set -euo pipefail

readonly OP8_URL="https://github.com/dekefake/hackios-op8pro.git"
readonly OP8_BRANCH="instantnoodlep"
readonly OP8_COMMIT="37f3812923fa29e1fe470f15a6abc0fe1bfdbc03"
readonly CORE_URL="https://github.com/oosexgang/hakios-xnu-kernel.git"
readonly CORE_BRANCH="main"
readonly CORE_COMMIT="63fc2b4633bac3af8e57dadab9f5a8d4cb940438"

die() {
  printf 'prepare-hackios-workspace: ERROR: %s\n' "$*" >&2
  exit 1
}

need() {
  command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

for cmd in git rsync python3 bash; do need "$cmd"; done

DEST=${1:-"$HOME/hackios-workspaces/instantnoodle-ios165"}
mkdir -p "$(dirname "$DEST")"
DEST="$(cd "$(dirname "$DEST")" && pwd)/$(basename "$DEST")"

[ ! -e "$DEST" ] || die "destination already exists; refusing to overwrite it: $DEST"

TMP=$(mktemp -d)
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

printf '%s\n' "[1/5] Clone pinned OnePlus 8 device/kernel source"
git clone --filter=blob:none --no-checkout --branch "$OP8_BRANCH" "$OP8_URL" "$DEST"
git -C "$DEST" checkout --detach "$OP8_COMMIT"
[ "$(git -C "$DEST" rev-parse HEAD)" = "$OP8_COMMIT" ] || die "OnePlus source revision mismatch"

printf '%s\n' "[2/5] Clone pinned HakiOS iOS 16.5 userland source"
git clone --filter=blob:none --no-checkout --branch "$CORE_BRANCH" "$CORE_URL" "$TMP/core"
git -C "$TMP/core" checkout --detach "$CORE_COMMIT"
[ "$(git -C "$TMP/core" rev-parse HEAD)" = "$CORE_COMMIT" ] || die "HakiOS userland revision mismatch"

printf '%s\n' "[3/5] Import userland, iOS image scripts, prebuilts and missing build tools"
for path in userland sysimage; do
  [ ! -e "$DEST/$path" ] || die "unexpected existing path in OnePlus source: $path"
  cp -a "$TMP/core/$path" "$DEST/$path"
done

mkdir -p "$DEST/prebuilt"
[ ! -e "$DEST/prebuilt/userland" ] || die "unexpected existing path: prebuilt/userland"
cp -a "$TMP/core/prebuilt/userland" "$DEST/prebuilt/userland"

# Bring in helper files that the separate userland repository used to provide.
# --ignore-existing is intentional: OnePlus-specific versions always win.
rsync -a --ignore-existing "$TMP/core/tools/" "$DEST/tools/"

# The upstream build script applies XNU before creating its SDK overlay. However,
# xnu/apply.sh calls hfs-stage.sh, which copies TargetConditionals.h from that
# overlay. Bootstrap stage 1 first, then apply XNU, then build stage-2 libraries.
python3 - "$DEST/common/build.sh" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text()
old = "\t\t[ -d xnu-src ] || xnu/apply.sh\n\t\t[ -x xnu-deps/host/bin/ld64 ] || xnu-deps/setup.sh\n"
new = (
    "\t\tif [ ! -x xnu-deps/host/bin/ld64 ] || "
    "[ ! -f xnu-deps/sdk/iPhoneOS16.5.xnu.sdk/usr/include/TargetConditionals.h ]; then\n"
    "\t\t\txnu-deps/setup.sh --stage1 || die \"XNU dependency stage 1 failed\"\n"
    "\t\tfi\n"
    "\t\t[ -d xnu-src ] || xnu/apply.sh || die \"XNU source apply failed\"\n"
    "\t\txnu-deps/setup.sh --stage2 || die \"XNU dependency stage 2 failed\"\n"
)
if text.count(old) != 1:
    raise SystemExit("expected the exact upstream XNU build-order block once")
path.write_text(text.replace(old, new, 1))
print("XNU bootstrap order corrected: dependency stage 1 -> apply XNU -> dependency stage 2.")
PY

# The pinned public OnePlus source has one malformed unified-diff hunk header
# in xnu/hackios.patch (bsd/conf/files): 6 old lines, 57 new lines, but it
# declares 55 new lines. Correct only that metadata in this temporary workspace;
# do not alter the upstream repository or any source-code line.
python3 - "$DEST/xnu/hackios.patch" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
text = path.read_text()
bad = "@@ -109,6 +109,55 @@ bsd/dev/munge.c"
good = "@@ -109,6 +109,57 @@ bsd/dev/munge.c"
if text.count(bad) != 1:
    raise SystemExit("expected exactly one known malformed XNU hunk header")
text = text.replace(bad, good, 1)
lines = text.splitlines()
for index, line in enumerate(lines):
    match = re.match(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@", line)
    if not match:
        continue
    old_expected = int(match.group(2) or 1)
    new_expected = int(match.group(4) or 1)
    old_seen = new_seen = 0
    cursor = index + 1
    while cursor < len(lines) and (old_seen < old_expected or new_seen < new_expected):
        item = lines[cursor]
        if item.startswith(("diff --git ", "@@ ", "--- ", "+++ ")):
            break
        if item.startswith(" "):
            old_seen += 1
            new_seen += 1
        elif item.startswith("-"):
            old_seen += 1
        elif item.startswith("+"):
            new_seen += 1
        elif item.startswith("\\"):
            pass
        else:
            raise SystemExit(f"unrecognised patch line at {cursor + 1}: {item!r}")
        cursor += 1
    if old_seen != old_expected or new_seen != new_expected:
        raise SystemExit(
            f"corrupt patch hunk at line {index + 1}: "
            f"expected {old_expected}/{new_expected}, got {old_seen}/{new_seen}"
        )
path.write_text(text)
print("XNU patch metadata corrected; all 234 hunks have matching line counts.")
PY

# The OnePlus common/build.sh still checks ios165/rootfs, while the pinned
# userland scripts use ../sysimage. This local-only alias satisfies that check
# without changing either repository's tracked files.
[ ! -e "$DEST/ios165" ] || die "unexpected existing path: ios165"
ln -s sysimage "$DEST/ios165"

printf '%s\n' "[4/5] Verify pinned tree layout and target versions"
test -f "$DEST/common/devices/instantnoodle.conf" || die "instantnoodle profile missing"
test -f "$DEST/userland/build.sh" || die "userland/build.sh missing"
test -f "$DEST/sysimage/unpack.sh" || die "sysimage/unpack.sh missing"
test -d "$DEST/prebuilt/userland" || die "prebuilt userland missing"
grep -q 'xnu-8796.121.2' "$DEST/xnu-env.sh" || die "XNU 8796.121.2 is not selected"
grep -q '20F66__iPhone10,3_6' "$DEST/userland/build.sh" || die "userland build is not pinned to 20F66"
grep -q 'DARWIN=../sysimage' "$DEST/userland/build.sh" || die "userland image path is not the expected sysimage layout"
grep -q 'ios165/rootfs' "$DEST/common/build.sh" || die "OnePlus common build path changed; review the compatibility alias"

python3 - "$DEST/common/build.sh" <<'PY'
from pathlib import Path
import sys

lines = Path(sys.argv[1]).read_text().splitlines()
stage1 = next((i for i, line in enumerate(lines) if line.strip().startswith("xnu-deps/setup.sh --stage1")), -1)
apply = next((i for i, line in enumerate(lines) if line.strip().startswith("[ -d xnu-src ] || xnu/apply.sh")), -1)
stage2 = next((i for i, line in enumerate(lines) if line.strip().startswith("xnu-deps/setup.sh --stage2")), -1)
if min(stage1, apply, stage2) < 0 or not stage1 < apply < stage2:
    raise SystemExit("XNU build bootstrap order is not stage1 -> apply -> stage2")
PY

bash -n "$DEST/common/build.sh"
bash -n "$DEST/common/run.sh"
bash -n "$DEST/userland/build.sh"
bash -n "$DEST/sysimage/unpack.sh"
bash -n "$DEST/xnuloader/build.sh"
python3 -m compileall -q "$DEST/userland" "$DEST/sysimage" "$DEST/tools/apfs"

printf '%s\n' "[5/5] Source assembly complete"
printf 'Workspace: %s\n' "$DEST"
printf 'OnePlus source: %s (%s)\n' "$OP8_BRANCH" "$OP8_COMMIT"
printf 'iOS 16.5 userland: %s (%s)\n' "$CORE_BRANCH" "$CORE_COMMIT"
printf '\nNext steps (not run by this script):\n'
printf '  1. Supply your own iPhone10,3/iPhone10,6 iOS 16.5 (20F66) Restore IPSW.\n'
printf '  2. From the workspace, run: sysimage/unpack.sh /path/to/20F66_Restore.ipsw\n'
printf '  3. Build the standard RAM images (not FLASHBOOT=1): common/build.sh instantnoodle\n'
printf '  4. Test the same images in QEMU: common/run.sh qemu-virt 1200\n'
printf '  5. Only after QEMU passes, run the RAM-only phone path: common/run.sh instantnoodle 900\n'
printf '\nDo not use FLASHBOOT=1 or ufs=2 root_apfs=ufs_darwin for the first phone test; those expect an iOS root already stored in userdata.\n'
printf 'No phone was connected, no fastboot command was run, and no partition was written.\n'
