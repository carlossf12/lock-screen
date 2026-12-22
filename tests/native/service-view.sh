#!/usr/bin/env bash
set -euo pipefail

plugin=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
host_shell=/usr/share/omarchy/shell
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT

# Stage only UI files. Service.qml, the manifest, IPC and Preview entry points
# are absent. Keep Quickshell out of the host display, buses and runtime dir.
mkdir -p "$sandbox"/{Commons,Ui,fixtures}
cp -r -- "$plugin"/{LockView.qml,Settings.qml,LockBackgroundConfig.js,assets,components} "$sandbox/"
cp -- "$plugin/tests/native/service-view.qml" "$sandbox/shell.qml"
cp -- "$plugin/tests/qml/fixtures/alignment.png" "$sandbox/fixtures/"
cp -- "$(command -v quickshell)" "$sandbox/view-smoke"

timeout 20s bwrap --unshare-all --new-session --die-with-parent --clearenv \
  --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/lib /lib64 --symlink usr/bin /bin \
  --ro-bind /etc/fonts /etc/fonts --proc /proc --dev /dev --dir /run --tmpfs /tmp \
  --perms 0700 --dir /tmp/runtime --dir /tmp/home --dir /tmp/config --dir /tmp/cache --dir /tmp/data \
  --ro-bind "$sandbox" /work --ro-bind "$host_shell/Commons" /work/Commons --ro-bind "$host_shell/Ui" /work/Ui --chdir /work \
  --setenv PATH /usr/bin:/bin --setenv HOME /tmp/home --setenv LANG C.UTF-8 \
  --setenv XDG_RUNTIME_DIR /tmp/runtime --setenv XDG_CONFIG_HOME /tmp/config \
  --setenv XDG_CACHE_HOME /tmp/cache --setenv XDG_DATA_HOME /tmp/data \
  --setenv QT_QPA_PLATFORM offscreen \
  --setenv OMARCHY_PATH /usr/share/omarchy \
  /work/view-smoke --no-color -p /work/shell.qml 2>&1 | tee "$sandbox/evidence.log"
grep -q 'SERVICE_VIEW_SMOKE_PASS' "$sandbox/evidence.log"
