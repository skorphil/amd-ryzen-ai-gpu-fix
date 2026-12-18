#!/bin/bash
# =============================================================================
# Minimal AMD Strix GPU Stability Fix
# =============================================================================
# This script applies the essential fix for AMD Strix Point display hangs:
# - amdgpu.dcdebugmask=0x410 (disables PSR, PSR-SU and Panel Replay)
#
# Other workarounds have been DEPRECATED - see docs/TECHNICAL_DETAILS.md.
# =============================================================================

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Check root
if [[ $EUID -ne 0 ]]; then
   echo -e "${RED}Error: This script must be run as root (use sudo)${NC}"
   exit 1
fi

echo -e "${BLUE}=== AMD Strix GPU Minimal Fix ===${NC}"
echo ""

# Configuration
GRUB_DEFAULT="/etc/default/grub"
REQUIRED_PARAM="amdgpu.dcdebugmask=0x410"

# Check if GRUB config exists
if [[ ! -f "$GRUB_DEFAULT" ]]; then
    echo -e "${RED}Error: $GRUB_DEFAULT not found${NC}"
    exit 1
fi

# Check if the exact parameter is already present
if grep -qE "^GRUB_CMDLINE_LINUX=.*[ \"]${REQUIRED_PARAM}[ \"]" "$GRUB_DEFAULT"; then
    echo -e "${YELLOW}Note: $REQUIRED_PARAM is already configured${NC}"
else
    echo -e "${BLUE}Setting $REQUIRED_PARAM in GRUB...${NC}"

    # Backup original
    cp "$GRUB_DEFAULT" "$GRUB_DEFAULT.backup.$(date +%Y%m%d%H%M%S)"

    # Replace any older amdgpu.dcdebugmask value (e.g. 0x10) so only one remains
    sed -i -E '/^GRUB_CMDLINE_LINUX=/ s/ ?amdgpu\.dcdebugmask=[^ "]*//' "$GRUB_DEFAULT"

    # Add parameter to GRUB_CMDLINE_LINUX (creating it if it doesn't exist)
    if grep -q "^GRUB_CMDLINE_LINUX=" "$GRUB_DEFAULT"; then
        sed -i "s/^GRUB_CMDLINE_LINUX=\"/GRUB_CMDLINE_LINUX=\"$REQUIRED_PARAM /" "$GRUB_DEFAULT"
    else
        echo "GRUB_CMDLINE_LINUX=\"$REQUIRED_PARAM\"" >> "$GRUB_DEFAULT"
    fi

    echo -e "${GREEN}✓ Set $REQUIRED_PARAM${NC}"
fi

echo ""
echo -e "${BLUE}Updating GRUB bootloader...${NC}"

# Update GRUB based on distribution
if command -v grub2-mkconfig >/dev/null 2>&1; then
    if [[ -f /boot/grub2/grub.cfg ]]; then
        grub2-mkconfig -o /boot/grub2/grub.cfg >/dev/null 2>&1
        echo -e "${GREEN}✓ GRUB updated (BIOS)${NC}"
    elif [[ -f /boot/efi/EFI/*/grub.cfg ]]; then
        grub2-mkconfig -o /boot/efi/EFI/*/grub.cfg >/dev/null 2>&1
        echo -e "${GREEN}✓ GRUB updated (UEFI)${NC}"
    fi
elif command -v update-grub >/dev/null 2>&1; then
    update-grub >/dev/null 2>&1
    echo -e "${GREEN}✓ GRUB updated${NC}"
else
    echo -e "${YELLOW}Warning: Could not find GRUB update command${NC}"
    echo "         Please run: grub2-mkconfig -o /boot/grub2/grub.cfg"
fi

echo ""
echo -e "${GREEN}=== Fix Applied ===${NC}"
echo ""
echo "PSR, PSR-SU and Panel Replay are disabled via $REQUIRED_PARAM."
echo ""
echo -e "${YELLOW}IMPORTANT: A REBOOT IS REQUIRED${NC} for changes to take effect."
echo ""
echo "After reboot, verify with: bash check-gpu-stability.sh"
echo ""
echo "See docs/TECHNICAL_DETAILS.md for deprecated workarounds and their removal rationale."
