# SPDX-FileCopyrightText: © 2026 Nfrastack <code@nfrastack.com>
#
# SPDX-License-Identifier: MIT

ARG BASE_IMAGE

FROM ${BASE_IMAGE} AS nfx-builder

ARG \
    BUSYBOX_VERSION \
    IMAGE_BASE_MODULES \
    NFX_VERSION=develop \
    NFX_REPO_URL=https://github.com/nfrastack/nfx \
    GO_VERSION=1.27.5 \
    IMAGE_MODULES="+busybox"

COPY modules /usr/src/modules/
COPY features /usr/src/features/

ENV PATH=/usr/local/go/bin:${PATH}

RUN (command -v apk >/dev/null && apk add --no-cache build-base curl git linux-headers make tar || (echo 'Acquire::ForceIPv4 "true";' > /etc/apt/apt.conf.d/99-force-ipv4 && apt-get update && apt-get install -y --no-install-recommends build-essential curl git ca-certificates tar)) && \
    ARCH=$(uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64/arm64/' -e 's/i[36]86/386/' -e 's/armv[0-9]l/arm/') && \
    curl -sSL "https://go.dev/dl/go${GO_VERSION}.linux-${ARCH}.tar.gz" | tar xfz - -C /usr/local && \
    git clone ${NFX_REPO_URL} /usr/src/nfx && \
    cd /usr/src/nfx && git checkout ${NFX_VERSION} && \
    cd /usr/src/nfx/src && \
    go mod download && \
    if [ -f /usr/src/features/features.yaml ]; then \
        cp /usr/src/features/features.yaml internal/license/features.yaml && \
        go run ./cmd/features-gen -schema internal/license/features.yaml -out internal/license/features_gen.go || exit 1; \
    fi && \
    NFX_COMMIT=$(cd /usr/src/nfx && git rev-parse --short HEAD 2>/dev/null || echo "local") && \
    NFX_BUILD_TIME=$(date -u +%Y-%m-%dT%H:%M:%SZ) && \
    CGO_ENABLED=0 GOOS=linux GOARCH=${ARCH} go build -trimpath -mod=mod -tags nfx_age -ldflags "-s -w -X main.Version=${NFX_VERSION} -X main.buildCommit=${NFX_COMMIT} -X main.BuildTime=${NFX_BUILD_TIME}" -o ./nfx-admin ./cmd/nfx && \
    CGO_ENABLED=0 GOOS=linux GOARCH=${ARCH} go build -trimpath -mod=mod -tags "nfx_age nfx_runtime" -ldflags "-s -w -X main.Version=${NFX_VERSION} -X main.buildCommit=${NFX_COMMIT} -X main.BuildTime=${NFX_BUILD_TIME}" -o ./nfx ./cmd/nfx && \
    mkdir -p /rootfs/container/build/go.sum.d && cp /usr/src/nfx/src/go.sum /rootfs/container/build/go.sum.d/nfx.sum && \
    mkdir -p /rootfs/usr/local/bin && \
    cp /usr/src/nfx/src/nfx /usr/src/nfx/src/nfx-admin /rootfs/usr/local/bin/ && \
    export PATH="/rootfs/usr/local/bin:${PATH}" && \
    IMAGE_NAME="${IMAGE_NAME:-nfrastack/base}" nfx build log add Go "${GO_VERSION}" golang.org && \
    for _m in $(printf '%s' "${IMAGE_BASE_MODULES},${IMAGE_MODULES}" | tr ', ' '  '); do \
        case "${_m}" in +*) ;; *) continue ;; esac; \
        _mod=${_m#+}; \
        case "${_mod}" in nfx) continue ;; esac; \
        if [ -f "/usr/src/modules/${_mod}/build.sh" ]; then echo "module: ${_mod}" >&2; sh "/usr/src/modules/${_mod}/build.sh" || exit 1; \
        else echo "unknown module: ${_m}" >&2; exit 1; fi; \
    done && \
    if [ -d /container/build ]; then mkdir -p /rootfs/container/build && cp -a /container/build/. /rootfs/container/build/; fi

FROM ${BASE_IMAGE}

LABEL \
        org.opencontainers.image.title="Base" \
        org.opencontainers.image.description="Container Base Image" \
        org.opencontainers.image.authors="Nfrastack <code@nfrastack.com>" \
        org.opencontainers.image.url="https://hub.docker.com/r/nfrastack/base" \
        org.opencontainers.image.documentation="https://github.com/nfrastack/container-base/blob/main/README.md" \
        org.opencontainers.image.source="https://github.com/nfrastack/container-base.git" \
        org.opencontainers.image.vendor="Nfrastack <https://www.nfrastack.com>" \
        org.opencontainers.image.licenses="MIT"

ARG     \
        GIT_SHA \
        IMAGE_BASE_MODULES \
        IMAGE_MODULES="+busybox" \
        IMAGE_NAME \
        TIMEZONE=Etc/GMT

ENV     \
        PATH=$PATH:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        IMAGE_NAME="nfrastack/base" \
        IMAGE_REPO_URL="https://github.com/nfrastack/container-base/"

ENTRYPOINT ["/init"]

COPY CHANGELOG.md /usr/src/build_image/CHANGELOG.md
COPY LICENSE /usr/src/build_image/LICENSE
COPY README.md /usr/src/build_image/README.md
COPY rootfs/ /
COPY --from=nfx-builder /rootfs/ /

RUN set -eux; \
    eval "$(nfx info)" && \
    DISTRO="${distro}" && \
    IMAGE_DIR=$(printf '%s' "${IMAGE_NAME}" | tr '/' '_') && \
    case "${DISTRO}" in \
        alpine ) \
            if [ "$(grep -o '^PRETTY_NAME=.*' /etc/os-release | cut -d = -f2)" = '"Alpine Linux edge"' ] ; then \
                apk add merge-usr ; \
                merge-usr ; \
            fi ; \
            case "${variant}" in \
                3.[5-9] | 3.1[1-6] ) \
                    alpine_ssl=libressl ; \
                ;; \
                3.1[7-9] | 3.2[0-9] ) \
                    alpine_ssl=openssl ; \
                ;; \
            esac && \
            IMAGE_BASE_BUILD_DEPS=" \
                                         " \
                                         && \
            IMAGE_BASE_RUN_DEPS=" \
                                            ${alpine_ssl} \
                                            bash \
                                            ca-certificates \
                                            $(apk search libssl1* -q) \
                                            nano \
                                            tzdata \
                                       " \
        ;; \
        debian ) \
            IMAGE_BASE_BUILD_DEPS=" \
                                        " \
                                        && \
            IMAGE_BASE_RUN_DEPS=" \
                                            bash \
                                            ca-certificates \
                                            nano \
                                            tzdata \
                                " \
                                ; \
        echo 'Acquire::ForceIPv4 "true";' > /etc/apt/apt.conf.d/99-force-ipv4 ; \
        ;; \
    esac && \
    nfx package update && \
    nfx package upgrade && \
    nfx package install \
                        ${IMAGE_BASE_BUILD_DEPS} \
                        ${IMAGE_BASE_RUN_DEPS} \
                        && \
    mkdir -p \
            /container/build \
            /container/build/"${IMAGE_DIR}" \
            /container/cron \
            /container/state/init \
            /container/state/run \
            /etc/bash/ \
            /etc/services.d \
            /run/secrets \
            /usr/local/bin \
            /usr/local/sbin \
            /var/log/container \
            && \
    for _d in /usr /usr/local /usr/local/bin /usr/local/sbin; do \
        if [ -d "${_d}" ]; then chmod 755 "${_d}"; fi; \
    done && \
    find /container -type d -exec chmod 755 {} + && \
    find /container -type f -exec chmod a+r {} + && \
    chgrp -R 0 /container /run /var/log 2>/dev/null || true && \
    find /container /run /var/log -type d -exec chmod g+w {} + 2>/dev/null || true && \
    for _d in /certs /config /data /logs; do mkdir -p "${_d}" && chgrp 0 "${_d}" && chmod g+w "${_d}"; done && \
    chmod 1777 \
                /container/cron \
                /container/state \
                /container/state/init \
                /container/state/run \
                /etc/services.d \
                /var/log/container && \
    chmod 755 /etc && find /etc -type d -exec chmod 755 {} + && \
    find /etc/profile.d -mindepth 1 ! -name 'container.sh' -exec rm -rf {} + && \
    nfx build log image && \
    ln -snf /usr/share/zoneinfo/${TIMEZONE} /etc/localtime && \
    rm -rf /etc/timezone && \
    echo "${TIMEZONE}" > /etc/timezone && \
    case "${DISTRO}" in \
        "debian" ) \
            dpkg-reconfigure -f noninteractive tzdata ; \
        ;; \
    esac && \
    nfx install-symlinks && \
    ln -sf /usr/local/bin/nfx /init && \
    nfx build sbom snapshot --output /container/build/"${IMAGE_DIR}"/sbom-build.json --preserve-previous /container/build/"${IMAGE_DIR}"/sbom-parent.json --include-build-deps && \
    case "${DISTRO}" in \
        "alpine" ) \
            apk del musl-utils scanelf 2>/dev/null || true ; \
        ;; \
    esac && \
    nfx package remove ${IMAGE_BASE_BUILD_DEPS} && \
    nfx package cleanup && \
    for _d in /container/base/modules/*/; do \
        [ -d "${_d}" ] || continue; \
        nfx package install-deps "$(basename "${_d}")" || exit 1; \
    done && \
    nfx build sbom snapshot --output /container/build/"${IMAGE_DIR}"/sbom.json && \
    rm -rf /bin/busybox && \
    ln -snf /usr/local/bin/busybox /bin/busybox && \
    while IFS= read -r _applet || [ -n "${_applet}" ]; do \
        case "${_applet}" in ''|\#*) continue ;; esac && \
        for _dir in /bin /sbin /usr/bin /usr/sbin; do \
            if [ -L "${_dir}/${_applet}" ]; then \
                case "$(readlink "${_dir}/${_applet}")" in \
                    *busybox*) rm -f "${_dir}/${_applet}" ;; \
                esac ; \
            fi; \
        done; \
    done < /usr/share/busybox/busybox.drop && \
    rm -rf \
            /etc/*.apk.new \
            /etc/cron* \
            /etc/fstab \
            /etc/inputrc \
            /etc/issue \
            /etc/modprobe.d \
            /etc/modules* \
            /etc/motd \
            /etc/periodic \
            /etc/udhcpc \
            /media \
            /usr/bin/bunzip2 \
            /usr/bin/bzip2 \
            /usr/bin/crontab \
            /usr/bin/xzcat \
            /usr/sbin/cron \
            /usr/sbin/crond \
            /usr/sbin/killall5 \
            /usr/sbin/nologin \
            /usr/sbin/ntpd \
            /usr/sbin/rdate \
            /usr/sbin/rdev \
            /usr/sbin/readahead \
            /usr/sbin/rfkill \
            /usr/sbin/setlogcons \
            /usr/share/gnome/help/*/{*,.??*} \
            /usr/share/info/{*,.??*} \
            /usr/share/linda/{*,.??*} \
            /usr/share/lintian/overrides/{*,.??*} \
            /usr/share/misc \
            /usr/share/omf/*/*-*.emf \
            /usr/share/tabset \
            /usr/share/udhcpc \
            /var/spool/cron
