#!/usr/bin/env bash
# Build the native Debian package without writing to the host's system folders.
set -euo pipefail
umask 022
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$root"

if [[ $(dpkg --print-architecture) != amd64 || $(uname -m) != x86_64 ]]; then
    echo "Build this package on amd64 Debian or Ubuntu." >&2
    exit 1
fi

desktop=packaging/linux/omnideck-linux.desktop
desktop-file-validate "$desktop"
cargo build --locked --release --bin omnideck-linux
binary="${CARGO_TARGET_DIR:-target}/release/omnideck-linux"
version=$(sed -n 's/^version *= *"\(.*\)"/\1/p' Cargo.toml | head -n 1)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
test "$("$binary" --version)" = "OmniDeck $version"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pkg="$work/debian/omnideck"
doc="$pkg/usr/share/doc/omnideck"
install -Dm755 "$binary" "$pkg/usr/bin/omnideck-linux"
install -Dm644 "$desktop" "$pkg/usr/share/applications/omnideck-linux.desktop"
install -Dm644 ui/mark.png "$pkg/usr/share/icons/hicolor/128x128/apps/omnideck-linux.png"
install -Dm644 LICENSE "$doc/copyright"
install -m644 THIRD_PARTY.md vendor/eframe/LICENSE-MIT tools/nnnoiseless-LICENSE.txt "$doc/"
gzip -n -9 -c docs/linux.md > "$doc/README.md.gz"

# Discover versioned ELF dependencies on the build distribution. The window
# toolkit also loads the X11, Wayland and graphics libraries at runtime.
printf 'Source: omnideck\n\nPackage: omnideck\nArchitecture: amd64\n' > "$work/debian/control"
deps=$(cd "$work" && dpkg-shlibdeps -O -e"debian/omnideck/usr/bin/omnideck-linux" |
    sed -n 's/^shlibs:Depends=//p')
test -n "$deps"
size=$(du -sk "$pkg/usr" | cut -f1)
install -d -m755 "$pkg/DEBIAN"
cat > "$pkg/DEBIAN/control" <<EOF
Package: omnideck
Version: $version-1
Section: utils
Priority: optional
Architecture: amd64
Maintainer: Lucciannoo <94452033+Lucciannoo@users.noreply.github.com>
Installed-Size: $size
Homepage: https://github.com/Lucciannoo/OmniDeck
Depends: $deps, libx11-6, libx11-xcb1, libxcursor1, libxi6, libxrandr2, libxkbcommon0, libxkbcommon-x11-0, libwayland-client0, libwayland-cursor0, libwayland-egl1, libgl1, libegl1
Recommends: ffmpeg, xdg-utils, fonts-dejavu-core
Suggests: nodejs, yt-dlp, tesseract-ocr, poppler-utils, pulseaudio-utils, libreoffice-writer
Description: Desktop tools for media, documents and file management
 OmniDeck brings screen recording, media conversion, image editing and
 file utilities together in a native Linux application. Additional tools
 can be installed from the distribution as needed.
EOF
(
    cd "$pkg"
    find usr -type f -print0 | LC_ALL=C sort -z | xargs -0 md5sum > DEBIAN/md5sums
)
mkdir -p dist
out="dist/omnideck_${version}-1_amd64.deb"
dpkg-deb --root-owner-group -Zxz --build "$pkg" "$out"
dpkg-deb --info "$out"
dpkg-deb --contents "$out"
(cd dist && sha256sum "${out##*/}" > "${out##*/}.sha256")
