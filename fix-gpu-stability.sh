#!/bin/bash
# =============================================================================
# AMD Ryzen AI GPU Stability Fix
# =============================================================================
# Checks the system, then offers to apply or remove amdgpu.dcdebugmask=0x410
# (disables PSR, PSR-SU and Panel Replay).
#
# Other workarounds have been DEPRECATED - see docs/TECHNICAL_DETAILS.md.
# Usage: sudo bash fix-gpu-stability.sh
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

VERSION="1.2.0"

GRUB_DEFAULT="${GRUB_DEFAULT:-/etc/default/grub}"
CMDLINE_FILE="${CMDLINE_FILE:-/proc/cmdline}"
REQUIRED_PARAM="amdgpu.dcdebugmask=0x410"
REQUIRED_MASK=$((0x410))

# Prints the last amdgpu.dcdebugmask value found in a file (empty if none)
get_mask_value() {
    grep -oE '(^| |")amdgpu\.dcdebugmask=[^ "]+' "$1" 2>/dev/null | tail -n1 | cut -d= -f2
}

# True if the value includes all required bits (PSR, PSR-SU, Panel Replay)
has_required_bits() {
    local value=$1
    [[ -n "$value" ]] && (( (value & REQUIRED_MASK) == REQUIRED_MASK ))
}

# Asks a yes/no question on the terminal (works with: curl ... | sudo bash).
# Only "y" confirms. Enter or anything else cancels.
ask() {
    local answer=""
    if ! { printf '\n%s\n  Type y and press Enter to confirm, or just press Enter to cancel: ' "$1" > /dev/tty; } 2>/dev/null; then
        echo "No terminal available, nothing changed."
        return 1
    fi
    read -r answer < /dev/tty
    echo ""
    [[ "$answer" =~ ^[Yy]$ ]]
}

update_grub() {
    local cfg
    echo -e "${BLUE}Updating GRUB bootloader...${NC}"
    if command -v grub2-mkconfig >/dev/null 2>&1; then
        for cfg in /boot/grub2/grub.cfg /boot/efi/EFI/*/grub.cfg; do
            if [[ -f "$cfg" ]]; then
                grub2-mkconfig -o "$cfg" >/dev/null 2>&1
                echo -e "${GREEN}✓ GRUB updated ($cfg)${NC}"
                return
            fi
        done
    elif command -v update-grub >/dev/null 2>&1; then
        update-grub >/dev/null 2>&1
        echo -e "${GREEN}✓ GRUB updated${NC}"
        return
    fi
    echo -e "${YELLOW}Warning: Could not find GRUB update command${NC}"
    echo "         Please run: grub2-mkconfig -o /boot/grub2/grub.cfg"
}

apply_fix() {
    echo -e "${BLUE}Setting $REQUIRED_PARAM in GRUB...${NC}"
    cp "$GRUB_DEFAULT" "$GRUB_DEFAULT.backup.$(date +%Y%m%d%H%M%S)"

    # Replace any older amdgpu.dcdebugmask value (e.g. 0x10) so only one remains
    sed -i -E '/^GRUB_CMDLINE_LINUX=/ s/ ?amdgpu\.dcdebugmask=[^ "]*//' "$GRUB_DEFAULT"
    if grep -q "^GRUB_CMDLINE_LINUX=" "$GRUB_DEFAULT"; then
        sed -i "s/^GRUB_CMDLINE_LINUX=\"/GRUB_CMDLINE_LINUX=\"$REQUIRED_PARAM /" "$GRUB_DEFAULT"
    else
        echo "GRUB_CMDLINE_LINUX=\"$REQUIRED_PARAM\"" >> "$GRUB_DEFAULT"
    fi
    echo -e "${GREEN}✓ Set $REQUIRED_PARAM${NC}"

    update_grub
}

remove_fix() {
    echo -e "${BLUE}Removing amdgpu.dcdebugmask from GRUB...${NC}"
    cp "$GRUB_DEFAULT" "$GRUB_DEFAULT.bak-amd-strix-uninstall"
    sed -i -E '/^GRUB_CMDLINE_LINUX=/ s/ ?amdgpu\.dcdebugmask=[^ "]*//; s/^(GRUB_CMDLINE_LINUX=")  */\1/' "$GRUB_DEFAULT"
    echo -e "${GREEN}✓ Removed (backup: $GRUB_DEFAULT.bak-amd-strix-uninstall)${NC}"

    update_grub

    # Clean up files installed by older versions of this fix
    rm -f /etc/modprobe.d/amd-strix-stability.conf
    if command -v tuned-adm >/dev/null; then
        rm -rf /etc/tuned/profiles/*-amd-strix
        rm -f /etc/tuned/ppd.conf
        systemctl restart tuned tuned-ppd 2>/dev/null
    fi
    rm -f /usr/local/bin/check-gpu-stability.sh /usr/local/bin/fix-gpu-stability.sh
}

if [[ $EUID -ne 0 ]]; then
    echo -e "${RED}Error: This script must be run as root (use sudo)${NC}"
    exit 1
fi

echo -e "${BLUE}=== AMD Ryzen AI GPU Stability Fix v${VERSION} ===${NC}"
echo ""

if [[ ! -f "$GRUB_DEFAULT" ]]; then
    echo -e "${RED}Error: $GRUB_DEFAULT not found${NC}"
    exit 1
fi

RUNNING_VALUE=$(get_mask_value "$CMDLINE_FILE")
GRUB_VALUE=$(get_mask_value "$GRUB_DEFAULT")

if has_required_bits "$RUNNING_VALUE"; then
    echo -e "${GREEN}✓ Fix already in place${NC} (amdgpu.dcdebugmask=$RUNNING_VALUE is active)"
    echo ""
    if ask "Remove the fix? This deletes amdgpu.dcdebugmask from GRUB and restores the default panel power saving (PSR/Panel Replay)."; then
        remove_fix
        echo ""
        echo -e "${YELLOW}IMPORTANT: A REBOOT IS REQUIRED${NC} for the removal to take effect."
    else
        echo "Fix kept."
    fi
    exit 0
fi

if has_required_bits "$GRUB_VALUE"; then
    echo -e "${YELLOW}Fix is configured in GRUB but not active yet.${NC}"
    echo -e "${YELLOW}IMPORTANT: Reboot to apply it.${NC}"
    exit 0
fi

echo -e "${YELLOW}Fix not yet applied.${NC}"
if [[ -n "$RUNNING_VALUE" ]]; then
    echo "Current value: amdgpu.dcdebugmask=$RUNNING_VALUE (missing Panel Replay bit 0x400)"
fi
echo "This will set $REQUIRED_PARAM in $GRUB_DEFAULT and update GRUB."
echo ""

if ask "Apply the fix now? This sets amdgpu.dcdebugmask=0x410 in $GRUB_DEFAULT (a backup is kept)."; then
    apply_fix
    echo ""
    echo -e "${GREEN}=== Fix Applied ===${NC}"
    echo -e "${YELLOW}IMPORTANT: A REBOOT IS REQUIRED${NC} for changes to take effect."
    echo "After reboot, run this script again to confirm."
else
    echo "Not applied. Run this script again and answer 'y' to apply."
fi
