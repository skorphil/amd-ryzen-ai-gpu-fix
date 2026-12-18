#!/bin/bash
# Checks if the essential GPU stability mitigation is active on this system.

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m' # No Color

STABLE="${GREEN}${BOLD}[ STABLE ]${NC}"
VULN="${RED}${BOLD}[ VULNERABLE ]${NC}"

# PSR (0x10), PSR-SU (0x200) and Panel Replay (0x400)
REQUIRED_MASK=$((0x410))

echo -e "${BOLD}=== AMD Strix Point GPU Stability Check ===${NC}"
echo "Report generated on: $(date)"
echo ""

echo -e "${BOLD}[1/1] Kernel parameter${NC}"
CURRENT=$(grep -oE '(^| )amdgpu\.dcdebugmask=[^ ]+' /proc/cmdline | tail -n1 | cut -d= -f2)
if [[ -n "$CURRENT" ]] && (( ($CURRENT & REQUIRED_MASK) == REQUIRED_MASK )); then
    echo -e "  $STABLE amdgpu.dcdebugmask=$CURRENT is active (PSR, PSR-SU and Panel Replay disabled)"
    STATUS=0
else
    if [[ -z "$CURRENT" ]]; then
        echo -e "  $VULN amdgpu.dcdebugmask is NOT set (PSR and Panel Replay enabled, crash risk)"
    else
        echo -e "  $VULN amdgpu.dcdebugmask=$CURRENT is missing required bits (need 0x410, Panel Replay not disabled)"
    fi
    echo ""
    echo -e "${BOLD}Recommended Action:${NC}"
    echo "  Run: sudo bash fix-gpu-stability.sh, then reboot"
    STATUS=1
fi

echo ""
echo -e "${BOLD}Note:${NC} Other parameters (amdgpu.sg_display=0, snd_hda_intel power_save=0) are"
echo "  not checked. AMD developers advise against sg_display=0, and the audio fix is"
echo "  unverified. See docs/TECHNICAL_DETAILS.md. Not being set is the expected state."

exit $STATUS
