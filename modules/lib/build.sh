# SPDX-FileCopyrightText: © 2026 Nfrastack <code@nfrastack.com>
#
# SPDX-License-Identifier: MIT

# Shared helpers for container-base-modules install scripts. The old
# in-tree shell lib is gone on purpose; modules must not depend on
# it. Heavy lifting delegates to nfx applets (info, package, repo,
# user, group); this file is the thin glue: var-name indirection,
# build-log lines, and the module calling convention.
#
# Usage from a module: source "$(dirname "$0")/../lib/build.sh"

# container_info distro|variant|arch [alt] (see: nfx info).
# Falls back to /etc/os-release when nfx is not on PATH (builder
# stages, foreign images) so detection never hard-fails the build.
container_info() {
    case "$1" in
        distro|variant|arch) ;;
        *) echo "container_info: want 'distro|variant|arch', got '$1'" >&2; return 1 ;;
    esac
    if command -v nfx >/dev/null 2>&1; then
        nfx info "$@"
        return $?
    fi
    case "$1" in
        distro)
            if [ -f /etc/os-release ]; then
                _id=$(sed -n 's/^ID=//p' /etc/os-release | head -1 | tr -d '"')
                case "${_id}" in
                    alpine|debian|ubuntu) printf '%s\n' "${_id}"; return 0 ;;
                esac
            fi
            if [ -f /etc/alpine-release ]; then echo alpine; return 0; fi
            if [ -f /etc/debian_version ]; then echo debian; return 0; fi
            echo unknown
            ;;
        variant)
            if [ -f /etc/os-release ]; then
                _d=$(sed -n 's/^ID=//p' /etc/os-release | head -1 | tr -d '"')
                case "${_d}" in
                    alpine) sed -n 's/^VERSION_ID=//p' /etc/os-release | head -1 | tr -d '"' | cut -d. -f1,2; return 0 ;;
                    *) _c=$(sed -n 's/^VERSION_CODENAME=//p' /etc/os-release | head -1 | tr -d '"');
                       if [ -n "${_c}" ]; then printf '%s\n' "${_c}"; return 0; fi ;;
                esac
            fi
            echo ""
            ;;
        arch)
            _m=$(uname -m 2>/dev/null || echo unknown)
            if [ "$2" = "alt" ]; then
                case "${_m}" in
                    x86_64) _m="amd64" ;;
                    armv7l|armv6l) _m="arm" ;;
                esac
            fi
            printf '%s\n' "${_m}"
            ;;
    esac
}

# var_true VALUE -> 0 when TRUE/true/yes/1 (case-insensitive).
var_true() {
    case "$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')" in
        true|yes|1) return 0 ;;
    esac
    return 1
}

# _pkg_expand turns module *_DEPS var names into package lists;
# anything else passes through literally. Per-distro selection:
# FOO resolves FOO_<DISTRO> first (e.g. ZABBIXAGENT_RUN_DEPS ->
# ZABBIXAGENT_RUN_DEPS_ALPINE on alpine), falling back to FOO.
# Unset/empty still passes through literally so typos fail loud
# at the package manager instead of installing nothing silently.
_pkg_expand() {
    _out=""
    _suffix=""
    _d="$(container_info distro 2>/dev/null || true)"
    case "${_d}" in
        alpine|debian|ubuntu)
            _suffix="$(printf '%s' "${_d}" | tr '[:lower:]' '[:upper:]')"
            ;;
    esac
    for _a in "$@"; do
        case "${_a}" in
            [A-Z_]*)
                _v=""
                if [ -n "${_suffix}" ]; then
                    eval "_v=\${${_a}_${_suffix}:-}"
                fi
                if [ -z "${_v}" ]; then
                    eval "_v=\${${_a}:-}"
                fi
                if [ -n "${_v}" ]; then
                    _out="${_out} ${_v}"
                else
                    _out="${_out} ${_a}"
                fi
                ;;
            *) _out="${_out} ${_a}" ;;
        esac
    done
    printf '%s\n' "${_out}"
}

# package update | install ... | remove ... | build go [...]
# (see: nfx package). *_DEPS names expand first, like the old shell.
package() {
    _cmd=${1:-}; shift || true
    case "${_cmd}" in
        update|upgrade|install|remove|clean|list)
            # shellcheck disable=SC2086
            nfx package "${_cmd}" $(_pkg_expand "$@")
            ;;
        build)
            _lang="${1:-}"; shift || true
            case "${_lang}" in
                go) package_build_go "$@" ;;
                *) echo "package build: unsupported language '${_lang}' (want: go)" >&2; return 2 ;;
            esac
            ;;
        *)
            echo "package: usage: package update|install|remove|build [...] (see: nfx package)" >&2
            return 2
            ;;
    esac
}

# package build go [version] [buildtime]: ensure a Go toolchain exists
# (download it when missing). Nothing is registered to keep; the
# caller decides what stays.
package_build_go() {
    if command -v go >/dev/null 2>&1; then
        return 0
    fi
    _ver=""
    for _a in "$@"; do
        case "${_a}" in
            buildtime) ;;
            *) if [ -z "${_ver}" ]; then _ver="${_a}"; fi ;;
        esac
    done
    if [ -z "${_ver}" ]; then
        _ver="${GO_VERSION:-${GOLANG_VERSION:-}}"
    fi
    if [ -z "${_ver}" ]; then
        echo "package build go: no toolchain found and no version given (pass one or set GO_VERSION)" >&2
        return 1
    fi
    echo "package build go: installing Go ${_ver}..."
    _arch=$(nfx info arch alt)
    mkdir -p /usr/src/go
    if ! curl -sSL "https://dl.google.com/go/go${_ver}.linux-${_arch}.tar.gz" | tar xfz - --strip 1 -C /usr/src/go; then
        echo "package build go: download failed" >&2
        return 1
    fi
    ln -sf /usr/src/go/bin/go /usr/local/bin/go
    ln -sf /usr/src/go/bin/gofmt /usr/local/bin/gofmt 2>/dev/null || true
    container_build_log add "Go" "${_ver}" "golang.org"
}

# clone_git_repo URL [ref] [dest] (see: nfx build repo clone).
# Shell parity: the old helper left you inside the fresh clone,
# so callers can git rev-parse/make immediately. nfx prints its
# result as export lines; eval them here (caller runs sourced).
clone_git_repo() {
    if [ -z "${1:-}" ]; then
        echo "clone_git_repo: need a URL" >&2
        return 1
    fi
    _out="$(nfx build repo clone "$@")" || return $?
    eval "${_out}"
    if [ -z "${GIT_REPO_SRC:-}" ]; then
        echo "clone_git_repo: nfx reported no destination" >&2
        return 1
    fi
    cd "${GIT_REPO_SRC}" || return 1
}

# create_user USER [UID] [GROUP] [GID] [HOME] [SHELL]
create_user() {
    if [ -z "${1:-}" ]; then
        echo "create_user: no username" >&2
        return 99
    fi
    _u="$1"; _uid="${2:-}"; _g="${3:-$1}"; _gid="${4:-$2}"
    _home="${5:-/dev/null}"; _sh="${6:-/sbin/nologin}"
    _args=""
    [ -n "${_uid}" ] && _args="${_args} --uid ${_uid}"
    [ -n "${_gid}" ] && _args="${_args} --gid ${_gid}"
    # shellcheck disable=SC2086
    nfx user add --group "${_g}" --home "${_home}" --shell "${_sh}" ${_args} "${_u}"
}

# create_group GROUP [GID]
create_group() {
    if [ -z "${1:-}" ]; then
        echo "create_group: no groupname" >&2
        return 99
    fi
    if [ -n "${2:-}" ]; then
        nfx group add --gid "$2" "$1"
    else
        nfx group add "$1"
    fi
}

# delete_user USER / delete_group GROUP
delete_user() {
    if [ -z "${1:-}" ]; then
        echo "delete_user: no username" >&2
        return 99
    fi
    nfx user del "$1"
}

delete_group() {
    if [ -z "${1:-}" ]; then
        echo "delete_group: no groupname" >&2
        return 99
    fi
    nfx group del "$1"
}

# container_build_log add <name> <version> <source>
# container_build_log remove <name>
# ADD: lines feed nfx buildlog:<name> version banners.
container_build_log() {
    _op=${1:-}; _name=${2:-}; _ver=${3:-}; _src=${4:-}
    _img=${IMAGE_NAME:-"nfrastack/base"}
    _log="/container/build/$(printf '%s' "${_img}" | tr '/' '_')/build.log"
    mkdir -p "$(dirname "${_log}")" 2>/dev/null || return 0
    case "${_op}" in
        add)
            printf '%s | ADD: %s %s | %s\n' "$(date -u '+%Y-%m-%d %H:%M:%S GMT')" "${_name}" "${_ver}" "${_src}" >> "${_log}" 2>/dev/null || true
            ;;
        remove)
            printf '%s | REMOVE: %s\n' "$(date -u '+%Y-%m-%d %H:%M:%S GMT')" "${_name}" >> "${_log}" 2>/dev/null || true
            ;;
        *)
            echo "container_build_log: usage: ... add|remove ..." >&2
            return 2
            ;;
    esac
}
