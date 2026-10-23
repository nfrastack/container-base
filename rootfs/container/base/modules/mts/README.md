# Container Base Addon - MTS

## Purpose

Modern replacement of `ts` (moreutils). Prepends a timestamp to every line of a log stream, without requiring Perl.

mts reads standard input, prepends a timestamp to each line, and writes to standard output. It can also run a command while keeping stdout and stderr stamped separately, tee output to a file, and propagate the wrapped command exit code.

## Availability

* Alpine (all variants)
* Debian (all variants)


## Environment Variables

| Parameter        | Description                          | Default                            |
| ---------------- | ------------------------------------ | ---------------------------------- |
| `MTS_VERSION`    | Version (git tag) to build           | `1.0.0`                            |
| `MTS_REPO_URL`   | Git repository to build from         | `https://github.com/nfrastack/mts` |
| `MTS_BINARY`     | Path of the installed binary         | `/usr/local/bin/mts`               |

## References

* https://github.com/nfrastack/mts
