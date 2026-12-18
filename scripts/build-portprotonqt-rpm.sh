#!/usr/bin/env bash
# Builds out/rpms/portprotonqt-git-<version>-<release>.x86_64.rpm from
# upstream PortProtonQt Git (Linux-Gaming).
set -euo pipefail

PROJ_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REF="${1:-HEAD}"
REL="${2:-alt1}"
SRC_URL="https://git.linux-gaming.ru/Linux-Gaming/PortProtonQt.git"

TMP="$(mktemp -d /tmp/portprotonqt-rpm.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

git clone -q "$SRC_URL" "$TMP/src"
if [ "$REF" != "HEAD" ]; then
	git -C "$TMP/src" checkout -q "$REF"
fi

COUNT="$(git -C "$TMP/src" rev-list --count HEAD)"
SHORT="$(git -C "$TMP/src" rev-parse --short=10 HEAD)"
VER="${COUNT}.${SHORT}"

git -C "$TMP/src" archive --format=tar.gz \
	--prefix="portprotonqt-git-${VER}/" \
	-o "$TMP/portprotonqt-git-${VER}.tar.gz" HEAD
cp "$PROJ_DIR/packaging/portprotonqt-git.spec" "$TMP/portprotonqt-git.spec"

podman run --rm -v "$PROJ_DIR:/work:z" -v "$TMP:/src:z" localhost/alt-kernelbuild:latest sh -c '
set -eu
apt-get update -qq
apt-get install -y -qq \
	meson ninja-build rpm-build-python3 gcc gettext git-core pkg-config \
	libvulkan-devel libSDL3-devel \
	libavformat-devel libavcodec-devel libavutil-devel \
	libswscale-devel libswresample-devel \
	libwebp-devel libjxl-devel \
	libwayland-client-devel libX11-devel >/dev/null

TOP=/tmp/rpmbuild-ppqt
rm -rf "$TOP"
mkdir -p "$TOP"/{SOURCES,SPECS,BUILD,RPMS,SRPMS,home}
cp /src/portprotonqt-git-*.tar.gz "$TOP/SOURCES/"
cp /src/portprotonqt-git.spec "$TOP/SPECS/"

id builder >/dev/null 2>&1 || useradd -u 1000 -m -s /bin/sh builder
chown -R builder:builder "$TOP"
runuser -u builder -- env HOME="$TOP/home" rpmbuild -bb \
	--define "_topdir $TOP" \
	--define "pkg_version '"$VER"'" \
	--define "pkg_release '"$REL"'" \
	"$TOP/SPECS/portprotonqt-git.spec" >/tmp/rpmbuild-ppqt.log 2>&1

mkdir -p /work/out/rpms
rm -f /work/out/rpms/portprotonqt-git-*.rpm
for f in "$TOP"/RPMS/x86_64/portprotonqt-git-*.rpm; do
	case "$f" in *debuginfo*) continue ;; esac
	cp -a "$f" /work/out/rpms/
done
ls -lh /work/out/rpms/portprotonqt-git-*.rpm
'
