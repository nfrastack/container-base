# nfrastack/container-base

## About

This repository provides a modular container base image designed to accelerate the creation of downstream application containers. It includes a suite of commonly required features and modules, enabling rapid development and customization for a wide range of use cases.

* Supporting [Alpine Linux](https://www.alpinelinux.org) 3.5-3.25
* Supporting [Debian Linux](https://www.debian.org) Trixie, Bookworm, Bullseye, Buster
* Multi Processes - Utilize an initialization system to self contain entire application within the image.
* User Management - Update User ID and Group ID permissions dynamically
* Messaging - Send messages from within container
* Monitoring - Track application and container metrics
* Logging - Allow for logrotation, or shipping to centralized log collector
* Scheduling - Execute tasks at specific times
* Secrets Management - Inject secrets or grab from central repository during runtime
* Firewalling - Block or allow remote hosts based on patterns
* VPN - Run VPN clients within the container
* and many customizable settings.

## Maintainer

- [Nfrastack](https://www.nfrastack.com)

## Table of Contents

- [About](#about)
- [Maintainer](#maintainer)
- [Installation](#installation)
  - [Prebuilt Images](#prebuilt-images)
  - [Multi-Architecture Support](#multi-architecture-support)
  - [Build from Source](#build-from-source)
  - [Running as Rootless](#running-as-rootless)
- [Configuration](#configuration)
  - [Persistent Storage](#persistent-storage)
  - [Environment Variables](#environment-variables)
    - [Container Options](#container-options)
    - [Container Logging Options](#container-logging-options)
    - [Container Process Watchdog Options](#container-process-watchdog-options)
    - [Modules Options](#modules-options)
    - [Networking Lookup Override Options](#networking-lookup-override-options)
    - [Script Override Options](#script-override-options)
    - [Permissions Options](#permissions-options)
- [Developing / Overriding](#developing--overriding)
- [Debug Mode](#debug-mode)
- [Shell Access](#shell-access)
- [Support & Maintenance](#support--maintenance)
- [Security](#security)
- [License](#license)

## Installation

### Prebuilt Images
Images are available on the [Github Container Registry](https://github.com/nfrastack/container-base/pkgs/container/container-base).

A valid Nfrastack license is required for gated functionality. Without one the container still starts and every plain default and normal init stage runs, but these stay off:

* advanced configuration defaults (`.advanced` files)
* custom files and custom scripts (`base.custom.files`, `base.custom.scripts`)
* loops over more than 3 items
* decryption of `.age` content

Licenses are verified offline inside the container; nothing is sent to Nfrastack. Get a license at [www.nfrastack.com](https://www.nfrastack.com). A license for any container product unlocks its own product and everything it is built on (for example, a `mariadb` license unlocks `base` functionality).

```
(container platform) pull ghcr.io/nfrastack/container-base:(image_tag)
(container platform) pull docker.io/nfrastack/base:(image_tag)

```

Image tag syntax is:

`<image>:<optional tag>-<distribution>_<distribution_release>_<optional_features>`

Example:

`ghcr.io/nfrastack-container-base:2026.1.0-alpine_3.25_core` or

`ghcr.io/nfrastack-container-base:alpine_3.25` or

`ghcr.io/nfrastack-container-base:debian_trixie`

* An optional tag may exist that matches the [CHANGELOG](CHANGELOG.md)
* Distribution can either be `alpine` or `debian`
* Disribution release varies - see the registry for availability
* Features
  * `core` - Includes `nfx` (init system is nfx, mail via `nfx smtp`)
  * `hardened` (as a `-hardened` tag suffix, eg `alpine_3.25-hardened`) - Same image with unneeded packages, docs, package-manager metadata, and disabled-module code stripped, shells restricted to root-only, and layers squashed .


#### Multi-Architecture Support

Images are built for `amd64` and `arm64`.

### Build from Source

Clone this repository and build the image with your preferred container builder. Customize modules as needed - see the [MODULES documentation](/rootfs/container/base/modules) for details.

### Running as Rootless

With a user namespace (rootless Podman, Docker userns remap) the container runs as container-root and everything works. Ports below 1024 cannot be bound, use high ports on web images (`APP_LISTEN_PORT=8000`). Firewall management requires privileges, leave `CONTAINER_ENABLE_FIREWALL=FALSE`. Images run fine with all capabilities dropped (`--cap-drop=all`; add `NET_BIND_SERVICE` only for low ports).

```
(container platform) run -d --name base --cap-drop=all -e CONTAINER_ENABLE_SCHEDULING=TRUE nfrastack/base
```

With `--user` and no user namespace the image degrades: user and group management, timezone setup, and the firewall are skipped (`CONTAINER_ROOTLESS`, auto detected from the euid). Readiness waits do not block on unwritable state, console logging works, the log file is skipped when unwritable, and the scheduler runs without persisting outcome state.
Mount volumes owned by the runtime user for anything that must persist. Secrets mounted under `/run/secrets` are picked up automatically. Schedule fragments are only trusted when root- or self-owned and never world-writable (untrusted files are skipped with a notice). Application images that write configuration under `/etc` need a user namespace for rootless operation - using plain `--user` in your container startup only suits base services.

## Configuration

### Persistent Storage

The following directories are used for configuration and can be optionally mapped for persistent storage.

| Directory  | Description                        |
| ---------- | ---------------------------------- |
| `/var/log` | Container, other log files         |

### Environment Variables

Below is the complete list of available options that can be used to customize your installation.

* Variables showing an 'x' under the `_FILE` column can be used for storing the information inside of a file, useful for secrets.
* Variables showing an 'x' under the `Advanced` column require a valid Nfrastack license (advanced functionality).

#### Container Options

| Parameter                 | Description                                                                                 | Default    | Advanced |
| ------------------------- | ------------------------------------------------------------------------------------------- | ---------- | -------- |
| `CONTAINER_NAME`          | Used for setting entries in Monitoring and Log Shipping                                     | (hostname) |          |
| `TIMEZONE`                | Set Timezone                                                                                | `Etc/GMT`  |          |
| `CONTAINER_INIT_PARALLEL` | Run independent base init stages in parallel | `TRUE`     |          |

#### Container Logging Options

| Parameter                             | Description                                                               | Default                            | Advanced |
| ------------------------------------- | ------------------------------------------------------------------------- | ---------------------------------- | -------- |
| `CONTAINER_COLORIZE_OUTPUT`           | Enable/Disable colorized console output                                   | `TRUE`                             |          |
| `CONTAINER_ENABLE_CUSTOM_BASH_PROMPT` | TODO Set a different bash prompt then '(imagename):(version) HH:MM:SS # ' |                                    | x        |
| `CONTAINER_ENABLE_LOG_TIMESTAMP`      | Prefix this images container logs with timestamp                          | `TRUE`                             |          |
| `CONTAINER_LOG_LEVEL`                 | Control level of output of container `INFO`, `WARN`, `NOTICE`, `DEBUG`    | `NOTICE`                           |          |
| `CONTAINER_LOG_PREFIX_TIME_FMT`       | Timestamp Time Format                                                     | `%H:%M:%S`                         |          |
| `CONTAINER_LOG_PREFIX_DATE_FMT`       | Timestamp Date Format                                                     | `%Y-%m-%d`                         |          |
| `CONTAINER_LOG_PREFIX_SEPERATOR`      | Timestamp seperator                                                       | `-`                                |          |
| `CONTAINER_LOG_FILE_LEVEL`            | Control level of output of container `INFO`, `WARN`, `NOTICE`, `DEBUG`    | `DEBUG`                            | x        |
| `CONTAINER_LOG_FILE_NAME`             | Internal Container Logs filename                                          | `/var/log/container/container.log` | x        |
| `CONTAINER_LOG_FILE_PATH`             | Path where to find the internal container logs                            | `/var/log/container/`              | x        |
| `CONTAINER_LOG_FILE_PREFIX_TIME_FMT`  | Timestamp Time Format                                                     | `%H:%M:%S`                         | x        |
| `CONTAINER_LOG_FILE_PREFIX_DATE_FMT`  | Timestamp Date Format                                                     | `%Y-%m-%d`                         | x        |
| `CONTAINER_LOG_FILE_PREFIX_SEPERATOR` | Timestamp seperator                                                       | `-`                                | x        |

#### Container Process Watchdog Options

This functionality is an attempt to avoid problems within the container that can "run away" from being executed too often.

Sample use cases:

* Alert slack channel when process has executed more than once
* Disable process from executing further if restarted 50 times
* Write to an additional log file..
* Change a file to display "Under Maintenance" on a webserver if this process isn't supposed to be run more than 1 time.

It will pass 5 arguments to a bash script titled the same name as the executing script or if not found, use the default `CONTAINER_PROCESS_HELPER_SCRIPT` below. Drop your files into the `CONTAINER_PROCESS_HELPER_PATH`.

For example, if `04-scheduling` was starting, it would look for `$CONTAINER_PROCESS_HELPER_PATH/04-scheduling` and if found execute it while passing the following arguments: DATE,TIME,SCRIPT_NAME,TIMES EXECUTED,HOSTNAME

e.g: `2025-07-01 23:01:04 04-scheduling 2 container`

Use the values in your own bash script using the `$1` `$2` `$3` `$4` `$5` syntax.
Change time and date and settings with these environment variables

| Parameter                                     | Description                                                     | Default                     | Advanced |
| --------------------------------------------- | --------------------------------------------------------------- | --------------------------- | -------- |
| `CONTAINER_ENABLE_PROCESS_COUNTER`            | Show how many times process has executed in console log         | `TRUE`                      | x        |
| `CONTAINER_ENABLE_PROCESS_HELPER`             |                                                                 | `TRUE`                      | x        |
| `CONTAINER_PROCESS_HELPER_PATH`               | Path to file external helper scripts                            | `/container/processhelper/` | x        |
| `CONTAINER_PROCESS_HELPER_SCRIPT`             | Default helper script name                                      | `processhelper.sh`          | x        |
| `CONTAINER_PROCESS_HELPER_DATE_FMT`           | Date format passed to external script                           | `%Y-%m-%d`                  | x        |
| `CONTAINER_PROCESS_HELPER_TIME_FMT`           | Time format passed to external script                           | `%H:%M:%S`                  | x        |
| `CONTAINER_PROCESS_RUNAWAY_PROTECTOR`         | Disables a service if executed more than (x) amount of times    | `TRUE`                      | x        |
| `CONTAINER_PROCESS_RUNAWAY_DELAY`             | Delay in seconds to restart process                             | `1`                         | x        |
| `CONTAINER_PROCESS_RUNAWAY_LIMIT`             | The amount of times it needs to restart before disabling        | `10`                        | x        |
| `CONTAINER_PROCESS_RUNAWAY_SHOW_OUTPUT_FINAL` | Show the program Output on the final execution before disabling | `TRUE`                      | x        |

#### Modules Options

Only valid if appropriate module has been installed within the image. See [MODULES documentation](/rootfs/container/base/modules) for more information to see other configurable options.

| Parameter                       | Description                                                                              | Default    | Advanced |
| ------------------------------- | ---------------------------------------------------------------------------------------- | ---------- | -------- |
| `CONTAINER_ENABLE_METRICS`      | Enable Metrics                                                                           | `TRUE`     | x        |
| `CONTAINER_ENABLE_MONITORING`   | Enable Monitoring of applications or metrics                                             | `FALSE`    |          |
| `CONTAINER_MONITORING_BACKEND`  | Monitoring agent to use - set by the monitoring module (eg `zabbix`)                   | (empty)    |          |
| `CONTAINER_ENABLE_MESSAGING`    | Enable Messaging services like SMTP                                                      | `FALSE`    |          |
| `CONTAINER_MESSAGING_BACKEND`   | Messaging backend - supported value is `nfx` (`smtp`)                                     | (empty)    |          |
| `CONTAINER_ENABLE_SCHEDULING`   | Enable Scheduled Tasks                                                                   | `FALSE`    |          |
| `CONTAINER_SCHEDULING_BACKEND`  | Scheduling backend - supported value is `nfx`                                            | `nfx`      |          |
| `CONTAINER_ENABLE_LOGROTATE`    | Enable Logrotate (if scheduling enabled)                                                 | `FALSE`    |          |
| `CONTAINER_ENABLE_HARDEN`        | Delete init-only helpers (nfx-admin) once init finishes                                  | `FALSE`    |          |
| `CONTAINER_HARDEN_ADMIN`         | Delete the nfx-admin helper when hardening (`FALSE` keeps admin applets)                  | `TRUE`     |          |
| `CONTAINER_HARDEN_PATHS`         | Extra paths to delete when hardening (comma separated)                                    | (empty)    |          |
| `CONTAINER_HARDEN_SHELLS`        | Also delete sh/bash when hardening                                                        | `FALSE`    |          |
| `CONTAINER_ENABLE_PERMISSIONS`  | Enable user/group remapping at boot (see Permissions Options)                            | `TRUE`     |          |
| `CONTAINER_ENABLE_SECRETS`      | Enable Secrets Management                                                                | `FALSE`    |          |
| `CONTAINER_ENABLE_VPN`          | Enable VPN client                                                                        | `FALSE`    |          |
| `CONTAINER_VPN_BACKEND`         | VPN backend - set by the VPN module (`tailscale`, `zerotier`)                            | (empty)    |          |
| `CONTAINER_ROOTLESS`            | Run without privileges (auto-detects non-root, skips user/timezone/firewall management)  | `FALSE`    |          |
| `CONTAINER_ENABLE_LOGSHIPPING`  | Enable Log Shipping                                                                      | `FALSE`    |          |
| `CONTAINER_LOGSHIPPING_BACKEND` | Log shipping backend - `nfx` is built in, `fluentbit` comes via module                   | (empty)    |          |
| `CONTAINER_ENABLE_FIREWALL`     | Enable Firewall Functionality                                                            | `FALSE`    |          |
| `CONTAINER_FIREWALL_BACKEND`    | What Firewall backend to use `iptables`                                                  | `iptables` |          |
| `CONTAINER_ENABLE_BLOCKER`      | Enable banning of repeat offenders                                                       | `FALSE`    |          |
| `BLOCKER_LOG_TYPE`              | Blocker output `console`, `file`, or `both`                                              | `BOTH`     |          |

Backend defaults are empty unless the base image ships that backend. `zabbix`, `fluentbit`, `tailscale`, and `zerotier` backends only exist when their module is installed (see [container-base-modules](https://github.com/nfrastack/container-base-modules)) - enabling the feature without its module leaves the service stopped.

##### Log Shipping Options

The `nfx` backend tails files inside this container, wraps each line in a JSON envelope, and forwards to TCP, HTTP, or syslog. It is a per container forwarder, not an aggregator. Multiple destinations may be enabled together.

| Parameter              | Description                                                             | Default                                          |
| ---------------------- | ----------------------------------------------------------------------- | ------------------------------------------------ |
| `NFX_SHIP_SOURCES`     | Semicolon-separated source specs: `path[,tag=T][,match=RE][,stream=S]`  | `/var/log/container/container.log,tag=container` |
| `NFX_SHIP_FORWARD`     | TCP `host:port` destination(s) comma separated - newline-delimited JSON | empty                                            |
| `NFX_SHIP_HTTP`        | HTTP POST URL destination(s) comma separated - one JSON array per chunk | empty                                            |
| `NFX_SHIP_SYSLOG`      | RFC5424 destination(s): `tcp://host:port` or `udp://host:port`          | empty                                            |
| `NFX_SHIP_STATE_DIR`   | Persistent chunk  cursor  and source offset directory                   | `/container/state/ship`                          |
| `NFX_SHIP_CHUNK_SIZE`  | Seal a chunk after it grows past this size                              | `1MB`                                            |
| `NFX_SHIP_STORAGE_MAX` | Maximum buffered size; oldest chunks are dropped past this limit        | `128MB`                                          |
| `NFX_SHIP_BACKOFF_MAX` | Maximum retry delay per destination                                     | `60s`                                            |
| `NFX_SHIP_SOURCE_DIR`  | Optional directory containing a `sources` file (one spec per line)      | `/container/logging/ship/`                       |
| `NFX_SHIP_LOG_PATH`    | Shipper log directory                                                   | `/var/log/ship/`                                 |
| `NFX_SHIP_LOG_FILE`    | Shipper log filename                                                    | `ship.log`                                       |

At least one destination and at least one existing source file are required. Missing files are tolerated individually and picked up when created. The configuration is validated during initialization. Invalid regexes, duplicate source paths, or missing outputs fail the init stage. With no destination configured, shipping is disabled with NOTICE.

Chunks and offsets survive restarts. TCP/HTTP delivery is at-least-once (a crash after send but before acknowledgement can replay a chunk), UDP syslog is at-most-once. When the storage cap is reached, oldest chunks are dropped and a counter is logged — the application is never blocked by an unavailable destination.

Configure at runtime with plain `docker -e` flags:

```bash
docker run -e NFX_SHIP_FORWARD='logs.example.net:5514' \
  -e NFX_SHIP_SOURCES='/var/log/container/container.log,tag=container;/var/log/app/app.log,tag=app,match=^ERR' \
  ...
```

##### Direct Exec Stream Shipping

With `CONTAINER_EXEC_BACKEND=nfx`, `run_daemon` can ship command stdout/stderr directly, without waiting for a file tail. This uses the same chunk store and destinations as the `nfx` logging backend.

| Parameter                               | Description                                  | Default                            |
| --------------------------------------- | -------------------------------------------- | ---------------------------------- |
| `CONTAINER_ENABLE_EXEC_SHIPPING`        | Ship output captured by `nfx exec`           | `FALSE`                            |
| `CONTAINER_EXEC_SHIPPING_FORWARD`       | TCP `host:port` destination(s)               | empty                              |
| `CONTAINER_EXEC_SHIPPING_HTTP`          | HTTP POST URL destination(s)                 | empty                              |
| `CONTAINER_EXEC_SHIPPING_SYSLOG`        | RFC5424 `tcp://` or `udp://` destination(s)  | empty                              |
| `CONTAINER_EXEC_SHIPPING_TAG`           | Envelope tag; defaults to the daemon prefix  | service prefix                     |
| `CONTAINER_EXEC_SHIPPING_MATCH`         | Go regexp filter on raw output lines         | empty                              |
| `CONTAINER_EXEC_SHIPPING_STATE_DIR`     | Durable state directory                      | `/container/state/ship/exec-<tag>` |
| `CONTAINER_EXEC_SHIPPING_CHUNK_SIZE`    | Seal a chunk past this size                  | `1MB`                              |
| `CONTAINER_EXEC_SHIPPING_STORAGE_MAX`   | Buffered-size cap                            | `128MB`                            |
| `CONTAINER_EXEC_SHIPPING_BACKOFF_MAX`   | Maximum destination retry delay              | `60s`                              |
| `CONTAINER_EXEC_SHIPPING_CLOSE_TIMEOUT` | Best-effort delivery wait after command exit | `5s`                               |

Console and file logging are unchanged. Each envelope distinguishes `stdout` from `stderr`.  A final `exec` envelope carries the command exit code. The same at-least-once/at-most-once and drop-counter rules apply. Do not tail and directly ship the same output unless duplicate delivery is intentional.

```bash
docker run -e CONTAINER_EXEC_BACKEND=nfx \
  -e CONTAINER_ENABLE_EXEC_SHIPPING=TRUE \
  -e CONTAINER_EXEC_SHIPPING_FORWARD=logs.example.net:5514 \
  ...
```

#### Networking Options
##### Firewall Options

Included when proper capabilities are set on image is the capability to set up detailed block / allow rules via a firewall on container start.
Presently only `iptables` is supported.
You must use run your containers with the following capabilities added: `NET_ADMIN`, `NET_RAW`

| Parameter                    | Description                             | Default    |
| ---------------------------- | --------------------------------------- | ---------- |
| `CONTAINER_ENABLE_FIREWALL`  | Enable Firewall Functionality           | `FALSE`    |
| `CONTAINER_FIREWALL_BACKEND` | What Firewall backend to use `iptables` | `iptables` |
| `CONTAINER_ENABLE_BLOCKER`   | Enable banning of repeat offenders      | `FALSE`    |
| `CONTAINER_FIREWALL_RULE_00`   | Firewall rule to execute                |            |
| `CONTAINER_FIREWALL_RULE_01`   | Next firewall rule to execute           |            |

One can use the `CONTAINER_FIREWALL_RULE_XX` environment variables to pass rules to the firewall. Rules are applied in numeric order (`_00`, `_01`, ...). In this example I am going to block someone from being able to access a port except if from a specific IP address:

```bash
CONTAINER_FIREWALL_RULE_00=-I INPUT -p tcp -m tcp -s 101.69.69.101 --dport 389 -j ACCEPT
CONTAINER_FIREWALL_RULE_01=-I INPUT -p tcp -m tcp -s 0.0.0.0/0 --dport 389 -j DROP
```

###### IPTables Options

Instead of relying on environment variables one can put a `iptables-restore` compatible ruleset below and it will be imported on container start.

| Parameter             | Description                                                 | Default                |
| --------------------- | ----------------------------------------------------------- | ---------------------- |
| `IPTABLES_RULES_PATH` | Path for IPTables Rules                                     | `/contianer/iptables/` |
| `IPTABLES_RULES_FILE` | IPTables Rules File to restore if exists on container start | `iptables.rules`       |

##### Networking Lookup Override Options

Sometimes you may need to add aliases or change the response of DNS lookups.. This will add an entry to the containers hosts file.

| Parameter                    | Description                                          |
| ---------------------------- | ---------------------------------------------------- |
| `CONTAINER_HOST_OVERRIDE_01` | Create manual hosts entry (add `_02`, `_03`, ... )   |

Make the value `<IP-or-resolvable-name> <name> [name...]`, eg `1.2.3.4 example.org example.com`. Entries are appended to `/etc/hosts` in numeric order at boot, tagged with the variable that added them. If the first field is not a literal IPv4 address it is resolved via DNS (unresolvable names are skipped, never written half-formed).

#### Script Override Options

This image can execute commands or scripts after the container initializes so that you can perform commands without having to rebuild the entire image or maintain a new codebase. Simply pass the command you wish to execute, or execute a script from the location from a mapped volume.

| Parameter                                      | Description                                                                                     | Default                    | Advanced |
| ---------------------------------------------- | ----------------------------------------------------------------------------------------------- | -------------------------- | -------- |
| `CONTAINER_CUSTOM_PATH`                        | Used for adding custom files into the image upon startup                                        | `/override/custom`         | x        |
| `CONTAINER_CUSTOM_SCRIPTS_PATH`                | Used for adding custom scripts to execute upon startup                                          | `/override/custom-scripts` | x        |
| `CONTAINER_INIT_PRE_COMMAND_<SCRIPTNAME>`      | If you wish to execute a command in the container before the service has initialized            |                            |          |
|                                                | enter it here, eg `CONTAINER_INIT_PRE_COMMAND_NGINX=echo 'pre nfrastack'`. If you pass a        |                            |          |
|                                                | filename as value , it will execute the file                                                    |                            |          |
| `CONTAINER_INIT_POST_COMMAND_<SCRIPTNAME>`     | If you wish to execute a command in the container after the service has initialized             |                            |          |
|                                                | enter it here, eg `CONTAINER_INIT_POST_COMMAND_NGINX=echo 'post nfrastack'`. If you pass a      |                            |          |
|                                                | filename as value , it will execute the file                                                    |                            |          |
| `CONTAINER_INIT_PRE_COMMAND`                   | If you wish to execute a command in the container before all services have initialized          |                            |          |
|                                                | enter it here.                                                                                  |                            |          |
| `CONTAINER_INIT_POST_COMMAND`                  | If you wish to execute a command in the container after all services have initialized           |                            |          |
|                                                | enter it here.                                                                                  |                            |          |
| `CONTAINER_SHUTDOWN_PRE_COMMAND`               | If you wish to execute a command in the container before the shutdown sequence starts           |                            |          |
|                                                | enter it here.                                                                                  |                            |          |
| `CONTAINER_SHUTDOWN_POST_COMMAND`              | If you wish to execute a command in the container after the shutdown sequence has completed     |                            |          |
|                                                | enter it here.                                                                                  |                            |          |
| `CONTAINER_SHUTDOWN_PRE_COMMAND_<SCRIPTNAME>`  | If you wish to execute a command in the container before the shutdown routines have initialized |                            |          |
|                                                | enter it here, eg `CONTAINER_SHUTDOWN_PRE_COMMAND_NGINX=echo 'pre nfrastack'`. If you pass a    |                            |          |
|                                                | filename as value , it will execute the file                                                    |                            |          |
| `CONTAINER_SHUTDOWN_POST_COMMAND_<SCRIPTNAME>` | If you wish to execute a command in the container after the shutdown routines have completed    |                            |          |
|                                                | enter it here, eg `CONTAINER_SHUTDOWN_POST_COMMAND_NGINX=echo 'post nfrastack'`. If you pass a  |                            |          |
|                                                | filename as value , it will execute the file                                                    |                            |          |


#### Permissions Options

If you wish to change the internal id for users and groups you can set environment variables to do so.
eg If you add `CONTAINER_USER_NGINX=1000` it will reset the container's `nginx` user id from `82` to `1000`.

Remapping runs at boot and only takes effect as root - under rootless (`--user` without a user namespace) user and group management is skipped with a notice. It is gated by `CONTAINER_ENABLE_PERMISSIONS` (default `TRUE`). This is what makes rootless and bind-mounted volumes work: match the container ids to your host UID/GID and files written on shared mounts come out owned correctly.

Use underscores in place of dashes (`CONTAINER_USER_MY_USER` targets `my-user`). Unknown users/groups are skipped without failing the boot.

| Parameter                         | Description                                                                 |
| --------------------------------- | --------------------------------------------------------------------------- |
| `CONTAINER_USER_<USERNAME>`       | The user's UID in /etc/passwd will be modified with new UID                 |
| `CONTAINER_GROUP_<GROUPNAME>`     | The group's GID in /etc/group and /etc/passwd will be modified with new GID |
| `CONTAINER_GROUP_ADD_<GROUPNAME>` | Comma-separated usernames to add to the group                               |
| `CONTAINER_GROUP_DEL_<GROUPNAME>` | Comma-separated usernames to remove from the group                          |

## Developing / Overriding

This base image is designed to be extended: downstream images layer application init steps, services, and defaults on top without forking the base. Initialization is declarative - each step is an `nfx` manifest, validated at boot (bad manifests fail closed instead of booting half-configured).

- Put env defaults in `rootfs/container/base/defaults/<name>` (`set_env KEY="default"` plus an `.advanced` file for `VAR=${VAR:-default}` fallbacks).
- Put init steps in `rootfs/container/base/init/init.d/NN-<name>.nfx` (INI-style `[init]` + `[step.*]` sections: `create_folder`, `render_template`, `exec`, `service_stop`, ... with `on-fail = exit|warn` and `[if:VAR=value]` gating).
- Validate manifests with `nfx container manifest <dir>` before building; a non-executable `.nfx` file next to a script is ignored until its runner lands, so pilots coexist with the code they replace.
- At runtime, drop user files into `CONTAINER_CUSTOM_PATH` (`/override/custom`) and hook commands via `CONTAINER_INIT_PRE_COMMAND[_<NAME>]` / `CONTAINER_INIT_POST_COMMAND[_<NAME>]` (and the `CONTAINER_SHUTDOWN_*` equivalents) instead of rebuilding - plain commands or paths to scripts under `CONTAINER_CUSTOM_SCRIPTS_PATH`.

| Parameter                     | Description                                                                          | Default     |
| ----------------------------- | ------------------------------------------------------------------------------------ | ----------- |
| `CONTAINER_SKIP_SANITY_CHECK` | Skip the checking to see if all scripts in /container/init/init.d executed correctly | `FALSE`     |
| `DEBUG_MODE`                  | Show all script output (set -x)                                                      | `FALSE`     |
| `SERVICE_NAME`                | Used for prefixing the script that is running                                        | `container` |

## Debug Mode

When using this as a base image, create statements in your startup scripts to check for existence of `DEBUG_MODE=TRUE`
and set various parameters in your applications to output more detail, enable debugging modes, and so on.
In this base image it does the following:

* Shows all script output (equivalent to set -x)

### Shell Access

For debugging and maintenance, `bash` and `sh` (via busybox) are available in standard images. Hardened (`-hardened`) images lock shells down to root only, so `docker exec` as a non-root user has no shell - debug those from a root shell or the standard tag.

## Support & Maintenance

- For community help, tips, and community discussions, visit the [Discussions board](../../discussions).
- For personalized support or a support agreement, see [Nfrastack Support](https://nfrastack.com/).
- To report bugs, submit a [Bug Report](issues/new). Usage questions may be closed as not-a-bug.
- Feature requests are welcome, but not guaranteed. For prioritized development, consider a support agreement.
- Updates are best-effort, with priority given to active production use and support agreements.

## Security

Do not report security issues in the public issue tracker. See
[SECURITY.md](SECURITY.md) for the private reporting channels, what is in
scope, and our disclosure policy.

## License

The configuration and scripts in this repository are licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

Running the container and using gated functionality is additionally subject to a Nfrastack license (see [Installation](#installation)). MIT covers this repository's contents, not the runtime entitlement.
