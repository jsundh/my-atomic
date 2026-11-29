#!/usr/bin/env bash
# Builds libfprint with the synatlsmoc driver for the Kensington VeriMark
# Desktop (047d:00f2). Runs in a throwaway stage; the library lands in /out.
set -oue pipefail

REPO=https://github.com/vojtapl/synaTudorMiS.git
COMMIT=5452637c1f67fb35b859571ffd5b594f9225d08f
PATCH_DIR="${CONFIG_DIRECTORY:-/tmp/files}/libfprint-verimark"
SRC=/tmp/synaTudorMiS
BUILD=/tmp/libfprint-build

dnf -y install \
    gcc gcc-c++ git meson ninja-build pkgconf-pkg-config \
    glib2-devel libgusb-devel libgudev-devel openssl-devel \
    cairo-devel pixman-devel nss-devel systemd-devel

(cd "${PATCH_DIR}" && sha256sum -c SHA256SUMS)

git init -q "${SRC}"
git -C "${SRC}" fetch -q --depth 1 "${REPO}" "${COMMIT}"
git -C "${SRC}" checkout -q --detach FETCH_HEAD
git -C "${SRC}" -c user.name=build -c user.email=build@localhost \
    am -q "${PATCH_DIR}"/0001-*.patch "${PATCH_DIR}"/0002-*.patch

meson setup "${BUILD}" "${SRC}/libfprint/libfprint" \
    -Ddrivers=default -Ddoc=false -Dgtk-examples=false \
    -Dintrospection=false -Dinstalled-tests=false
ninja -C "${BUILD}"
meson test -C "${BUILD}" synatlsmoc-kensington --print-errorlogs

"${BUILD}/libfprint/fprint-list-supported-devices" > "${BUILD}/supported-devices.txt"
grep -q '047d:00f2' "${BUILD}/supported-devices.txt"

install -Dm0755 "${BUILD}/libfprint/libfprint-2.so.2.0.0" /out/libfprint-2.so.2.0.0
ln -s libfprint-2.so.2.0.0 /out/libfprint-2.so.2
