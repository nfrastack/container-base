# SPDX-FileCopyrightText: © 2026 Nfrastack <code@nfrastack.com>
#
# SPDX-License-Identifier: MIT

if [ -n "${BASH_VERSION:-}" ] && [ -z "${CONTAINER_SHELL_LOADED:-}" ] ; then
    export CONTAINER_SHELL_LOADED=1
    if command -v nfx >/dev/null 2>&1 ; then
        eval "$(nfx shell-init)"
    fi
fi
