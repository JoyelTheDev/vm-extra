#!/usr/bin/env bash
set -euo pipefail

# ================================
#  Ubuntu 24.04 XRDP + XFCE Installer
#  Made by JoyelTheDev
# ================================

# -------- Colors --------
RED='\033[1;31m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
CYAN='\033[1;36m'
RESET='\033[0m'

# -------- Helpers --------
log()  { echo -e "${CYAN}[INFO]${RESET} $1"; }
ok()   { echo -e "${GREEN}[OK]${RESET}   $1"; }
warn() { echo -e "${YELLOW}[WARN]${RESET} $1"; }
err()  { echo -e "${RED}[ERROR]${RESET} $1"; }

# -------- Sudo Detection --------
if command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
else
    warn "sudo not found, running without sudo"
    SUDO=""
fi

# -------- Header --------
clear
cat << "EOF"
========================================================
$$\      $$\  $$$$$$\  $$\   $$\ $$$$$$\ $$\      $$\ 
$$$\    $$$ |$$  __$$\ $$ |  $$ |\_$$  _|$$$\    $$$ |
$$$$\  $$$$ |$$ /  $$ |$$ |  $$ |  $$ |  $$$$\  $$$$ |
$$\$$\$$ $$ |$$$$$$$$ |$$$$$$$$ |  $$ |  $$\$$\$$ $$ |
$$ \$$$  $$ |$$  __$$ |$$  __$$ |  $$ |  $$ \$$$  $$ |
$$ |\$  /$$ |$$ |  $$ |$$ |  $$ |  $$ |  $$ |\$  /$$ |
$$ | \_/ $$ |$$ |  $$ |$$ |  $$ |$$$$$$\ $$ | \_/ $$ |
\__|     \__|\__|  \__|\__|  \__|\______|\__|     \__|

--------------------------------------------------------
   Ubuntu 24.04 XRDP + XFCE Setup
   Clean • Fast • Stable • Google IDX Ready
   Made with ❤️  by JoyelTheDev
========================================================
EOF
sleep 1

# -------- OS Check --------
log "Checking Ubuntu version..."
if [ ! -f /etc/os-release ]; then
    err "Not running on Ubuntu 24.04"
    exit 1
fi

. /etc/os-release
if [ "$ID" != "ubuntu" ] || [ "$VERSION_ID" != "24.04" ]; then
    warn "This script is optimized for Ubuntu 24.04"
    read -p "Continue anyway? (y/N): " -n 1 -r
    echo
    [[ ! $REPLY =~ ^[Yy]$ ]] && exit 1
fi

# -------- Step 1 --------
log "[1/8] Updating system packages..."
$SUDO apt update -y && $SUDO apt upgrade -y
ok "System updated"

# -------- Step 2 --------
log "[2/8] Installing XFCE, XRDP, and required packages..."
$SUDO apt install -y \
    xfce4 \
    xfce4-goodies \
    xorgxrdp \
    xrdp \
    dbus-x11 \
    firefox \
    xdg-utils \
    xfce4-terminal \
    policykit-1 \
    network-manager-gnome
ok "Desktop environment installed"

# -------- Step 3 --------
log "[3/8] Configuring XRDP session..."
# Create .xsessionrc for proper session startup
cat > ~/.xsessionrc <<EOF
#!/bin/bash
# Set DBUS_SESSION_BUS_ADDRESS for proper session management
if [ -z "\$DBUS_SESSION_BUS_ADDRESS" ]; then
    eval \$(dbus-launch --sh-syntax --exit-with-session)
fi

# Start XFCE
startxfce4
EOF

# Configure xrdp session
mkdir -p ~/.local/share/xrdp
cat > ~/.local/share/xrdp/xsession <<EOF
#!/bin/bash
export XDG_SESSION_DESKTOP=xfce
export XDG_CURRENT_DESKTOP=XFCE
export XDG_RUNTIME_DIR=/run/user/\$(id -u)
export XDG_SESSION_TYPE=x11

# Fix for Wayland compatibility
export GDK_BACKEND=x11
export QT_QPA_PLATFORM=xcb

# Start XFCE
exec /usr/bin/startxfce4
EOF

chmod +x ~/.local/share/xrdp/xsession
chmod +x ~/.xsessionrc
ok "XRDP session configured"

# -------- Step 4 --------
log "[4/8] Configuring XRDP service..."
# Backup original config
$SUDO cp /etc/xrdp/xrdp.ini /etc/xrdp/xrdp.ini.backup

# Update xrdp configuration
$SUDO tee /etc/xrdp/xrdp.ini > /dev/null <<EOF
[Globals]
ini_version=2
bitmap_cache=yes
bitmap_compression=yes
port=3389
crypt_level=high
channel_code=1
max_bpp=32
tcp_nodelay=true
tcp_keepalive=true
tcp_send_buffer_bytes=32768
tcp_recv_buffer_bytes=32768

[Logging]
LogFile=xrdp.log
LogLevel=INFO
EnableSyslog=true
SyslogLevel=INFO

[Channels]
rdpdr=true
rdpsnd=true
drdynvc=true
cliprdr=true
rail=true

[Xorg]
name=Xorg
lib=libxup.so
username=ask
password=ask
ip=127.0.0.1
port=-1
code=20
EOF

# Create XRDP policy exception
$SUDO tee /etc/polkit-1/localauthority/50-local.d/45-allow-colord.pkla > /dev/null <<EOF
[Allow Colord all Users]
Identity=unix-user:*
Action=org.freedesktop.color-manager.create-device;org.freedesktop.color-manager.create-profile;org.freedesktop.color-manager.delete-device;org.freedesktop.color-manager.delete-profile;org.freedesktop.color-manager.modify-device;org.freedesktop.color-manager.modify-profile
ResultAny=no
ResultInactive=no
ResultActive=yes
EOF

ok "XRDP service configured"

# -------- Step 5 --------
log "[5/8] Fixing permissions and groups..."
# Add user to required groups
$SUDO usermod -a -G ssl-cert "$USER" || true
$SUDO usermod -a -G audio "$USER" || true
$SUDO usermod -a -G video "$USER" || true
$SUDO usermod -a -G plugdev "$USER" || true

# Set proper ownership
$SUDO chown -R "$USER:$USER" ~/.local/share/xrdp
ok "Permissions fixed"

# -------- Step 6 --------
log "[6/8] Setting up XFCE autostart..."
mkdir -p ~/.config/autostart

# Create fix for sound in XRDP
cat > ~/.config/autostart/pulseaudio-fix.desktop <<EOF
[Desktop Entry]
Type=Application
Name=PulseAudio Fix
Exec=pulseaudio --start
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF

# Create fix for xfce-panel
cat > ~/.config/autostart/xfce-panel-fix.desktop <<EOF
[Desktop Entry]
Type=Application
Name=XFCE Panel Restart
Exec=sh -c 'sleep 5 && xfce4-panel -r'
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF

ok "XFCE autostart configured"

# -------- Step 7 --------
log "[7/8] Enabling & restarting services..."
$SUDO systemctl enable xrdp
$SUDO systemctl restart xrdp
$SUDO systemctl enable xrdp-sesman
$SUDO systemctl restart xrdp-sesman

# Disable Wayland to force X11 (for better RDP compatibility)
if [ -f /etc/gdm3/custom.conf ]; then
    $SUDO sed -i 's/#WaylandEnable=false/WaylandEnable=false/' /etc/gdm3/custom.conf
fi

ok "Services configured and started"

# -------- Step 8 --------
log "[8/8] Final configuration and firewall setup..."
# Open RDP port
if command -v ufw >/dev/null 2>&1; then
    $SUDO ufw allow 3389/tcp
    $SUDO ufw reload
fi

# Check if services are running
if systemctl is-active xrdp >/dev/null 2>&1; then
    ok "XRDP is active and running"
else
    warn "XRDP service may need manual start"
    $SUDO systemctl start xrdp
fi

# Get IP address for connection info
IP_ADDRESS=$(hostname -I | awk '{print $1}' 2>/dev/null || echo "localhost")

ok "Setup complete"

# -------- Done --------
echo
echo "========================================================"
echo -e " 🎉 ${GREEN}Installation Complete!${RESET}"
echo
echo " ✅ XFCE Desktop Ready"
echo " ✅ XRDP Configured on port 3389"
echo " ✅ Firefox Installed"
echo " ✅ Audio and Clipboard support enabled"
echo
echo " 💻 Connect using:"
echo "     Windows RDP: mstsc.exe"
echo "     Address: ${GREEN}$IP_ADDRESS${RESET}"
echo "     Username: ${GREEN}$(whoami)${RESET}"
echo
echo " 🛠️  If you encounter issues:"
echo "     - Reboot the system"
echo "     - Check: sudo systemctl status xrdp"
echo "     - Review logs: tail -f /var/log/xrdp.log"
echo
echo " 🏷️  Credit: JoyelTheDev • Ubuntu 24.04"
echo "========================================================"
