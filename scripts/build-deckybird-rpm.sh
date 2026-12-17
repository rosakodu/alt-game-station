#!/usr/bin/env bash
# Builds out/rpms/deckybird-<version>-<release>.x86_64.rpm from overlay/opt/deckybird/DeckyBird.AppImage.
set -euo pipefail

PROJ_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VER="${1:-2026.51.0.2}"
REL="${2:-alt1}"
APP="$PROJ_DIR/overlay/opt/deckybird/DeckyBird.AppImage"

if [ ! -f "$APP" ]; then
	echo "Не найден $APP" >&2
	exit 1
fi

mkdir -p "$PROJ_DIR/out/rpms"

podman run --rm -v "$PROJ_DIR:/work:z" localhost/alt-kernelbuild:latest sh -c '
set -eu
TOP=/tmp/rpmbuild-deckybird
rm -rf "$TOP"
mkdir -p "$TOP/SOURCES" "$TOP/RPMS" "$TOP/BUILD" "$TOP/SRPMS"
cp -a /work/overlay/opt/deckybird/DeckyBird.AppImage "$TOP/SOURCES/DeckyBird.AppImage"
chown -R 1000:1000 "$TOP"
HOME=/tmp setpriv --reuid=1000 --regid=1000 --clear-groups rpmbuild -bb \
  --define "_topdir $TOP" \
  --define "pkg_version '"$VER"'" \
  --define "pkg_release '"$REL"'" \
  /work/packaging/deckybird.spec
rm -f /work/out/rpms/deckybird-*.rpm
cp -a "$TOP/RPMS/x86_64/"deckybird-*.rpm /work/out/rpms/
ls -lh /work/out/rpms/deckybird-*.rpm
'
