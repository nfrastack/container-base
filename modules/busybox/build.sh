#!/bin/sh
set -eu

BUSYBOX_VERSION=${BUSYBOX_VERSION:-"1.38.0"}
DROP=/usr/src/modules/busybox/busybox.drop

mkdir -p /usr/src/busybox
cd /usr/src/busybox
if [ ! -f busybox.tar.bz2 ] && [ ! -d .git ]; then
    if ! curl -sSL --retry 3 --retry-delay 5 --connect-timeout 30 --max-time 300 "https://busybox.net/downloads/busybox-${BUSYBOX_VERSION}.tar.bz2" -o busybox.tar.bz2; then
        echo "busybox: tarball download failed, falling back to GitHub mirror" >&2
        rm -f busybox.tar.bz2
        _BB_TAG=$(printf '%s' "${BUSYBOX_VERSION}" | tr '.' '_')
        if ! git clone --depth 1 --branch "${_BB_TAG}" https://github.com/mirror/busybox.git . 2>/dev/null; then
            git clone --depth 1 https://github.com/mirror/busybox.git .
        fi
    else
        tar xjf busybox.tar.bz2 --strip-components=1
    fi
fi
yes "" | make defconfig >/dev/null 2>&1
while IFS= read -r _applet || [ -n "${_applet}" ]; do
    case "${_applet}" in ''|\#*) continue ;; esac
    _cfg=$(printf '%s' "${_applet}" | tr '[:lower:]' '[:upper:]' | tr '.-' '_')
    case "${_cfg}" in NBD_CLIENT) _cfg=NBDCLIENT ;; esac
    _cfg="CONFIG_${_cfg}"
    if grep -q "^${_cfg}=" .config; then sed -i "s/^${_cfg}=.*$/# ${_cfg} is not set/" .config;
    else echo "busybox drop has no CONFIG option, skipping: ${_applet}" >&2; fi
done < "${DROP}"
if grep -q "^# CONFIG_STATIC is not set" .config; then sed -i "s/^# CONFIG_STATIC is not set$/CONFIG_STATIC=y/" .config; fi
make -j$(nproc 2>/dev/null || echo 2)
./busybox sh -c 'echo busybox self-test ok'
_applets=$(./busybox --list)
for _a in sh ash echo tar grep; do printf '%s\n' "${_applets}" | grep -qx "${_a}" || { echo "busybox: required applet missing: ${_a}" >&2; exit 1; }; done
for _a in crond httpd telnetd inetd crontab sendmail nc wget ip mount free top ps dpkg dpkg-deb; do if printf '%s\n' "${_applets}" | grep -qx "${_a}"; then echo "busybox: dropped applet present: ${_a}" >&2; exit 1; fi; done
mkdir -p \
            /rootfs/usr/local/bin \
            /rootfs/usr/bin \
            /rootfs/usr/sbin \
            /rootfs/usr/share/busybox \
            /rootfs/container/base/modules/busybox
cp ./busybox /rootfs/usr/local/bin/busybox
cp "${DROP}" /rootfs/usr/share/busybox/busybox.drop
cp \
        /usr/src/modules/busybox/run-deps.alpine \
        /usr/src/modules/busybox/run-deps.debian \
    /rootfs/container/base/modules/busybox/
for _d in usr/bin usr/sbin; do for _a in ${_applets}; do
    case "${_a}" in tar|gzip|gunzip|zcat|uncompress|realpath|readlink|date|getopt) continue ;; esac
    ln -sf /usr/local/bin/busybox /rootfs/${_d}/${_a}
done; done
while IFS= read -r _applet || [ -n "${_applet}" ]; do
    case "${_applet}" in ''|\#*) continue ;; esac
    for _d in usr/bin usr/sbin; do rm -f /rootfs/${_d}/${_applet}; done
done < "${DROP}"
rm -f /rootfs/linuxrc
