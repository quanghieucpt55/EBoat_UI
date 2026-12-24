#!/usr/bin/env bash
# Automated Ubuntu 24.04 LTS setup & build script for EBoatHMI on YPC (Intel HD 620)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
QT_VER="${QT_VER:-6.8.3}"
QT_BASE="${QT_BASE:-/opt/Qt}"
QT_ROOT="$QT_BASE/$QT_VER/gcc_64"
TARGET_USER="${SUDO_USER:-$USER}"

echo "=== [1/6] Installing Ubuntu 24.04 system & X11/OpenGL/WebEngine dependencies ==="
sudo apt-get update
sudo apt-get install -y \
    build-essential cmake ninja-build pkg-config git curl \
    python3-venv python3-pip \
    libgl1-mesa-dev libglu1-mesa-dev mesa-utils \
    libxkbcommon-dev libxkbcommon-x11-dev libxcb-cursor0 libxcb-icccm4 \
    libxcb-image0 libxcb-keysyms1 libxcb-randr0 libxcb-render-util0 \
    libxcb-shape0 libxcb-xfixes0 libxcb-xinerama0 libxcb-xkb1 \
    libnss3 libnspr4 libasound2t64 libdbus-1-3 libxtst6 libxi6 \
    libxcomposite1 libxdamage1 libxrandr2 libgbm1 libdrm2 libpulse0 \
    libfontconfig1 libfreetype6 libegl1 libopengl0 \
    libgstreamer1.0-0 gstreamer1.0-plugins-base gstreamer1.0-plugins-good \
    gstreamer1.0-plugins-bad gstreamer1.0-libav gstreamer1.0-alsa gstreamer1.0-pulseaudio \
    openbox onboard unclutter x11-xserver-utils dbus-x11 xterm

echo "=== [2/6] Installing Qt $QT_VER LTS (gcc_64 + WebEngine/Multimedia/SerialBus/Svg) ==="
if [ ! -x "$QT_ROOT/bin/qmake" ]; then
    sudo mkdir -p "$QT_BASE"
    sudo chown -R "$TARGET_USER:$TARGET_USER" "$QT_BASE"
    VENV_DIR="$HOME/.aqt-venv"
    python3 -m venv "$VENV_DIR"
    "$VENV_DIR/bin/pip" install --upgrade pip aqtinstall
    "$VENV_DIR/bin/aqt" install-qt linux desktop "$QT_VER" linux_gcc_64 \
        -O "$QT_BASE" \
        -m qtwebengine qtmultimedia qtserialport qtserialbus qtpositioning qtwebchannel qtshadertools qt5compat
fi

echo "=== [3/6] Building EBoatHMI Release (Linux Production Kiosk) ==="
cd "$REPO_DIR"
cmake -S . -B build-linux -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_PREFIX_PATH="$QT_ROOT" \
    -DEBOATHMI_PRODUCTION_MODE=ON \
    -DEBOATHMI_ENABLE_WEBENGINE=ON
cmake --build build-linux --parallel

echo "=== [4/6] Configuring serial (RS485), backlight udev & power permissions ==="
sudo usermod -aG dialout,video,audio,render "$TARGET_USER"

sudo tee /etc/udev/rules.d/90-eboat-backlight.rules >/dev/null <<'EOF'
ACTION=="add", SUBSYSTEM=="backlight", RUN+="/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="/bin/chmod g+w /sys/class/backlight/%k/brightness"
EOF
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=backlight || true

sudo tee /etc/sudoers.d/eboat-power >/dev/null <<EOF
$TARGET_USER ALL=(root) NOPASSWD: /bin/systemctl poweroff, /bin/systemctl reboot
EOF
sudo chmod 0440 /etc/sudoers.d/eboat-power

echo "=== [5/6] Installing EBoat Kiosk X11 session ==="
chmod +x "$REPO_DIR/scripts/linux/kiosk_session.sh"
sudo tee /usr/local/bin/eboat-kiosk-session >/dev/null <<EOF
#!/usr/bin/env bash
export EBOAT_APP_DIR="$REPO_DIR/build-linux"
export EBOAT_QT_ROOT="$QT_ROOT"
exec "$REPO_DIR/scripts/linux/kiosk_session.sh"
EOF
sudo chmod +x /usr/local/bin/eboat-kiosk-session

sudo tee /usr/share/xsessions/eboat-kiosk.desktop >/dev/null <<'EOF'
[Desktop Entry]
Name=EBoat HMI Kiosk
Comment=Dedicated fullscreen EBoat HMI operator panel
Exec=/usr/local/bin/eboat-kiosk-session
Type=Application
EOF

echo "=== [6/6] Fixing Intel HD 620 industrial panel anti-flicker GRUB flags ==="
if [ ! -f /etc/default/grub.bak ]; then
    sudo cp /etc/default/grub /etc/default/grub.bak
fi
if grep -q 'nomodeset' /etc/default/grub; then
    sudo sed -i 's/nomodeset//g' /etc/default/grub
fi
if ! grep -q 'i915.enable_psr=0' /etc/default/grub; then
    sudo sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT="\([^"]*\)"/GRUB_CMDLINE_LINUX_DEFAULT="\1 i915.enable_psr=0 i915.enable_fbc=0 i915.enable_dc=0"/' /etc/default/grub
fi
sudo update-grub

echo "=== DONE! Configure GDM/LightDM autologin to session 'eboat-kiosk' and reboot ==="
