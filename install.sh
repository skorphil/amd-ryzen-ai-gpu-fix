#!/bin/bash
# Installer for AMD Strix GPU Stability Fixes

if [[ $EUID -ne 0 ]]; then
   echo "This script must be run as root (use sudo)"
   exit 1
fi

echo "Installing AMD Strix GPU Stability Fixes..."

cp fix-gpu-stability.sh /usr/local/bin/
cp check-gpu-stability.sh /usr/local/bin/
chmod +x /usr/local/bin/fix-gpu-stability.sh
chmod +x /usr/local/bin/check-gpu-stability.sh

echo "Scripts installed to /usr/local/bin/"
echo "Applying stability fixes..."
bash /usr/local/bin/fix-gpu-stability.sh

echo "Installation complete. After rebooting, run 'check-gpu-stability.sh' to verify."
