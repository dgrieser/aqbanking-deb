# aqbanking-deb

Debian packages of [AqBanking](https://www.aquamaniac.de/rdm/projects/aqbanking)
and [Gwenhywfar](https://www.aquamaniac.de/rdm/projects/gwenhywfar), built from
the upstream release tarballs, for systems whose distribution ships a version
too old for decoupled TANs (such as BestSign or pushTAN in the app, which need
AqBanking 6.5.6 or later).

| Package | Built on | For |
| --- | --- | --- |
| `armhf` | `debian:bullseye` (under QEMU) | Raspberry Pi OS 11, 32-bit |
| `amd64` | `ubuntu:26.04` | Ubuntu 26.04 |

Each package, `aqbanking-local`, holds the command-line tools (`aqbanking-cli`,
`aqhbci-tool4`, ...) and libraries in `/usr/local`, without GUI. It conflicts
with the distribution's `aqbanking-tools`.

## Install

Download the `.deb` for your system from the
[releases](../../releases), check it against `SHA256SUMS`, then:

```sh
sudo apt install ./aqbanking-local_*.deb
aqbanking-cli versions
```

`apt` installs the libraries it depends on.

## Build

`build.sh` runs inside a container of the target system, downloads the
tarballs, checks them against the SHA-256 sums pinned in the script, builds,
and writes the package to `/out`:

```sh
docker run --rm -v "$PWD/build.sh:/build.sh:ro" -v "$PWD/out:/out" ubuntu:26.04 sh /build.sh
```

For another architecture, add `--platform linux/arm/v7` (QEMU must be
registered with binfmt); for a Debian release that moved to archive.debian.org,
such as bullseye, add `-e DEBIAN_ARCHIVE=1`. The workflow builds both packages on every push and
publishes them as a release for tags `v*`.

To update, change the versions, download ids and SHA-256 sums at the top of
`build.sh`; the [AqBanking files
page](https://www.aquamaniac.de/rdm/projects/aqbanking/files) and the
[Gwenhywfar files page](https://www.aquamaniac.de/rdm/projects/gwenhywfar/files)
list all three.

## License

AqBanking and Gwenhywfar are licensed under the GPL and LGPL; see the
tarballs. The build scripts here are MIT licensed.
