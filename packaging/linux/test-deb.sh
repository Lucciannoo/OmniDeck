#!/usr/bin/env bash
# Run only inside a fresh, disposable CI container with /packages mounted read-only.
set -euo pipefail
test -f /.dockerenv
cd /packages
packages=(omnideck_*_amd64.deb)
test "${#packages[@]}" -eq 1
deb="./${packages[0]}"
sha256sum -c "$deb.sha256"
test "$(dpkg-deb -f "$deb" Package)" = omnideck
version=$(dpkg-deb -f "$deb" Version)
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y --no-install-recommends "$deb"
test "$(dpkg-query -W -f='${Version}' omnideck)" = "$version"
test "$(omnideck-linux --version)" = "OmniDeck ${version%-*}"
omnideck-linux --list-tools | tail -n 1 | grep 'available on Linux'
test -s /usr/share/icons/hicolor/128x128/apps/omnideck-linux.png
desktop=/usr/share/applications/omnideck-linux.desktop
apt-get install -y --no-install-recommends desktop-file-utils libglib2.0-bin \
    dbus xvfb xauth xdotool libgl1-mesa-dri fonts-dejavu-core
desktop-file-validate "$desktop"

# Launch through the installed desktop entry as an ordinary desktop user.
useradd --create-home tester
cd /home/tester
runuser -u tester -- env LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a dbus-run-session -- bash -euc '
    gio launch "$1"
    id=$(timeout 30s xdotool search --sync --onlyvisible --name "^OmniDeck$" | head -n 1)
    test -n "$id"
    pid=$(xdotool getwindowpid "$id")
    test "$(readlink "/proc/$pid/exe")" = /usr/bin/omnideck-linux
    echo "OmniDeck opened from the desktop menu"
    kill "$pid"
' bash "$desktop"

apt-get remove -y omnideck
test ! -e /usr/bin/omnideck-linux
test ! -e "$desktop"
test ! -e /usr/share/icons/hicolor/128x128/apps/omnideck-linux.png
echo "Removal passed"
