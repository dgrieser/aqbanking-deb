#!/bin/sh
# Builds gwenhywfar and aqbanking (command-line tools, no GUI) into one .deb
# for /usr/local. Runs inside a Debian container of the target architecture.
set -eu

GWEN_VERSION=5.14.4
GWEN_ID=664
GWEN_SHA256=55bad83e73e91446b1bfb931a7d0988d963072631be3f29957a5d4dc9b31e0cf
AQB_VERSION=6.9.2
AQB_ID=654
AQB_SHA256=244b5f7a139f829928f5cdc3f5f7488517b3e8aa63625a92741c3efc1892bb3f

OUT=${OUT:-/out}
PREFIX=/usr/local
WORK=$(mktemp -d)
STAGE=$WORK/stage

export DEBIAN_FRONTEND=noninteractive
# Releases past their support, such as bullseye, are only on archive.debian.org.
if [ "${DEBIAN_ARCHIVE:-0}" = 1 ]; then
	CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
	rm -f /etc/apt/sources.list.d/*
	cat >/etc/apt/sources.list <<SOURCES
deb [check-valid-until=no] http://archive.debian.org/debian $CODENAME main
deb [check-valid-until=no] http://archive.debian.org/debian $CODENAME-updates main
deb [check-valid-until=no] http://archive.debian.org/debian-security $CODENAME-security main
SOURCES
fi
apt-get update
apt-get install -y --no-install-recommends ca-certificates curl build-essential \
	pkg-config gettext libgcrypt20-dev libgnutls28-dev libgmp-dev libxml2-dev \
	libxmlsec1-dev zlib1g-dev dpkg-dev file

fetch() { # name version id sha256
	curl -fsSL -o "$WORK/$1-$2.tar.gz" "https://www.aquamaniac.de/rdm/attachments/download/$3/$1-$2.tar.gz"
	echo "$4  $WORK/$1-$2.tar.gz" | sha256sum -c -
	tar -xzf "$WORK/$1-$2.tar.gz" -C "$WORK"
}
fetch gwenhywfar "$GWEN_VERSION" "$GWEN_ID" "$GWEN_SHA256"
fetch aqbanking "$AQB_VERSION" "$AQB_ID" "$AQB_SHA256"

JOBS=$(nproc)

cd "$WORK/gwenhywfar-$GWEN_VERSION"
./configure --prefix="$PREFIX" --with-guis="" --disable-static
make -j"$JOBS"
make install # aqbanking builds against it
make install DESTDIR="$STAGE"
ldconfig

cd "$WORK/aqbanking-$AQB_VERSION"
./configure --prefix="$PREFIX" --with-backends="aqhbci aqnone" --disable-static
make -j"$JOBS"
make install DESTDIR="$STAGE"

# package
ARCH=$(dpkg --print-architecture)
CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
VERSION="$AQB_VERSION+gwen$GWEN_VERSION~$CODENAME"
rm -rf "$STAGE$PREFIX/share/doc" "$STAGE$PREFIX/include" "$STAGE$PREFIX/lib/pkgconfig"
find "$STAGE" -name '*.la' -delete
find "$STAGE" -type f \( -name '*.so*' -o -perm -u+x \) -exec strip --strip-unneeded {} + 2>/dev/null || true

mkdir -p "$WORK/pkg/debian" "$STAGE/DEBIAN"
printf 'Source: aqbanking-local\n\nPackage: aqbanking-local\nArchitecture: any\n' >"$WORK/pkg/debian/control"
BINS=$(find "$STAGE" -type f \( -name '*.so*' -o -perm -u+x \) -exec sh -c 'file -b "$1" | grep -q ELF && echo "$1"' _ {} \;)
(cd "$WORK/pkg" && dpkg-shlibdeps -O -l"$STAGE$PREFIX/lib" $BINS) >"$WORK/shlibs"
DEPS=$(sed -n 's/^shlibs:Depends=//p' "$WORK/shlibs")
[ -n "$DEPS" ] || { echo "dpkg-shlibdeps found no dependencies" >&2; exit 1; }

cat >"$STAGE/DEBIAN/control" <<CONTROL
Package: aqbanking-local
Version: $VERSION
Architecture: $ARCH
Maintainer: aqbanking-deb build <noreply@localhost>
Depends: $DEPS, ca-certificates
Conflicts: aqbanking-tools
Section: utils
Priority: optional
Description: AqBanking $AQB_VERSION and Gwenhywfar $GWEN_VERSION in /usr/local
 Command-line tools (aqbanking-cli, aqhbci-tool4) and libraries, built from
 the upstream release tarballs without GUI.
CONTROL
printf '#!/bin/sh\nset -e\nldconfig\n' >"$STAGE/DEBIAN/postinst"
printf '#!/bin/sh\nset -e\nldconfig\n' >"$STAGE/DEBIAN/postrm"
chmod 0755 "$STAGE/DEBIAN/postinst" "$STAGE/DEBIAN/postrm"

mkdir -p "$OUT"
dpkg-deb --root-owner-group --build "$STAGE" "$OUT/aqbanking-local_${VERSION}_$ARCH.deb"
ls -l "$OUT"
