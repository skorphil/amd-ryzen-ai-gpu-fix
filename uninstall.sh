#!/bin/bash
# Uninstaller for AMD Strix GPU Stability Fixes

if [[ $EUID -ne 0 ]]; then
   echo "This script must be run as root (use sudo)"
   exit 1
fi

echo "Removing GPU stability fixes..."

# Remove audio modprobe config (optional fix)
rm -f /etc/modprobe.d/amd-strix-stability.conf

# Remove TuneD profiles left by older versions of the fix
if command -v tuned-adm >/dev/null; then
    rm -rf /etc/tuned/profiles/*-amd-strix
    rm -f /etc/tuned/ppd.conf
    systemctl restart tuned tuned-ppd 2>/dev/null
fi

# Remove amdgpu.dcdebugmask from GRUB and regenerate the config
GRUB_FILE="/etc/default/grub"
if [ -f "$GRUB_FILE" ] && grep -qE "amdgpu\.dcdebugmask=" "$GRUB_FILE"; then
    cp "$GRUB_FILE" "$GRUB_FILE.bak-amd-strix-uninstall"
    sed -i -E '/^GRUB_CMDLINE_LINUX=/ s/ ?amdgpu\.dcdebugmask=[^ "]*//' "$GRUB_FILE"
    if command -v grub2-mkconfig >/dev/null && [ -f /boot/grub2/grub.cfg ]; then
        grub2-mkconfig -o /boot/grub2/grub.cfg >/dev/null 2>&1
    elif command -v update-grub >/dev/null; then
        update-grub >/dev/null 2>&1
    fi
    echo "Removed amdgpu.dcdebugmask from $GRUB_FILE (backup: $GRUB_FILE.bak-amd-strix-uninstall)"
fi

# Remove scripts
rm -f /usr/local/bin/fix-gpu-stability.sh
rm -f /usr/local/bin/check-gpu-stability.sh

echo "Done. A reboot is required for the kernel parameter removal to take effect."
