# AMD Strix Point GPU Stability Fix

Fixes display freezes and black screens on AMD Strix-family laptops (Strix Point, Gorgon Point, Strix Halo) running **Linux kernel 7.0+**.

## The Issue

On affected systems the internal or external display freezes or goes black while the PC stays on. Input may stop responding, and OBS Studio can crash with hardware encoding.

The cause is the display engine's power-saving panel features: **Panel Self Refresh (PSR)**, PSR Selective Update (PSR-SU), and **Panel Replay**. They fail to resume the display pipeline. The fix disables all three with one kernel parameter.

Details, evidence, and removed workarounds: [docs/TECHNICAL_DETAILS.md](docs/TECHNICAL_DETAILS.md).

**Central source:** [drm/amd #4141](https://gitlab.freedesktop.org/drm/amd/-/work_items/4141): "7840U/780M: `flip_done timed out`, leads to frozen display." Reports from Framework, Fedora, Arch, and Red Hat link here. Upstream patches to fix `flip_done` timeouts were posted to amd-gfx in 2026 and are still under review.

**Tested with:** Ryzen AI 9 HX 370 + Radeon 890M, Fedora 44, kernel `7.2.9-200.fc44.x86_64`.

## Supported Platforms

| Platform | CPUs | Status |
|----------|------|--------|
| Strix Point | Ryzen AI 9 HX 370 / HX 365, Ryzen AI 7/5 300 | Reported and tested |
| Gorgon Point (Ryzen AI 400) | Ryzen AI 9 HX 475 / HX 470 / HX 465 | Same Radeon 890M and DCN 3.5 display engine. The fix should work, but not yet verified |
| Strix Halo | Ryzen AI Max+ 300 series | Not verified |

Laptops reported with this issue include ASUS Zenbook S16 and Vivobook, Minisforum AI X1, and Framework 13/16 (AI 300 series).

## Quick Fix

Download the script, read it, then run it. It checks the current state and offers to apply the fix, or to remove it if it is already in place:

```bash
curl -fsSLO https://github.com/skorphil/amd-ryzen-ai-gpu-fix/releases/latest/download/fix-gpu-stability.sh
less fix-gpu-stability.sh
sudo bash fix-gpu-stability.sh
```

- **Not applied:** asks `Apply now? [y/N]`, then sets `amdgpu.dcdebugmask=0x410` in `GRUB_CMDLINE_LINUX` (replacing any older value, with a backup) and regenerates the GRUB config.
- **Already applied:** reports `Fix already in place` and asks `Remove the fix? [y/N]`.

Reboot after applying or removing, then run the script again to confirm the state.

See [Releases](https://github.com/skorphil/amd-ryzen-ai-gpu-fix/releases) for the changelog.

If the freeze persists after the reboot, see [Troubleshooting](#troubleshooting).

### Applied changes

What `fix-gpu-stability.sh` changes, and why:

| Change | What it does and why it works | References |
|--------|-------------------------------|------------|
| `amdgpu.dcdebugmask=0x410` in GRUB | Sets bits `0x10` (PSR and PSR-SU) and `0x400` (Panel Replay) in the kernel's `DC_DEBUG_MASK`. The display driver then never enters the panel self-refresh states that hang the pipeline. The script replaces any older `dcdebugmask` value, so only one remains. | [amd_shared.h](https://github.com/torvalds/linux/blob/master/drivers/gpu/drm/amd/include/amd_shared.h), [Framework KB](https://knowledgebase.frame.work/psr-display-flicker-workaround-for-linux-SJTKb7VMl), [Omarchy #20631](https://github.com/omacom/omarchy/issues/20631) |
| GRUB config regenerated, backup kept | The parameter is read at boot, so the GRUB config must be rebuilt. The original file is saved as `/etc/default/grub.backup.<timestamp>`. | - |
| Removal (optional): old files cleaned up | Removes `amdgpu.dcdebugmask` from GRUB and the files from older versions (`/etc/modprobe.d/amd-strix-stability.conf`, TuneD profiles, scripts in `/usr/local/bin`). Backup kept as `/etc/default/grub.bak-amd-strix-uninstall`. | - |

Not changed: `amdgpu.sg_display=0`, `snd_hda_intel power_save=0`, and BIOS settings. See [docs/TECHNICAL_DETAILS.md](docs/TECHNICAL_DETAILS.md) for why.

### Optional: fixed BIOS UMA buffer

Helps stability but is not verified as required:

1. Reboot and enter BIOS (`Del`).
2. Go to **Advanced > Graphics Configuration**.
3. Set **UMA Frame Buffer Size** to **4GB** (or **8GB**). Do not use "Auto".

## Troubleshooting

- **Still freezing with `0x410`:** the reports cover this case. Try adding `0x2` (`amdgpu.dcdebugmask=0x412`, which also disables memory stutter). Change one thing at a time and note the result.
- **Check the active state:** `sudo cat /sys/kernel/debug/dri/*/eDP-1/psr_capability` and `.../replay_capability`. If Replay reports `Driver support: yes`, it was active before the fix.

## Uninstall

Run the same script and answer `y` to **Remove the fix?** when it reports the fix is in place. It removes the `amdgpu.dcdebugmask` parameter (backup saved as `/etc/default/grub.bak-amd-strix-uninstall`) and cleans up files from older versions. Reboot afterwards.

## References

- [AMD GitLab #4881](https://gitlab.freedesktop.org/drm/amd/-/issues/4881): DCN 3.5 GPU hangs
- [AMD GitLab #3675](https://gitlab.freedesktop.org/drm/amd/-/issues/3675): Strix Point PSR freezes
- [AMD GitLab #4141](https://gitlab.freedesktop.org/drm/amd/-/issues/4141): DMCUB and `flip_done` timeouts (no upstream fix yet)
- [Omarchy #20631](https://github.com/omacom/omarchy/issues/20631): Zenbook S16 (Ryzen AI 9 465) eDP Panel Replay freeze, fixed with `0x400`
- [Framework KB: PSR flicker workaround](https://knowledgebase.frame.work/psr-display-flicker-workaround-for-linux-SJTKb7VMl): `0x410` and Panel Replay
- [Framework community #71364](https://community.frame.work/t/71364): AMD GPU MES timeouts, including AMD's statement against `sg_display` and `mes` workarounds
- [ROCm/TheRock #1264](https://github.com/ROCm/TheRock/issues/1264): Radeon 890M compute and encode hangs
- [Linux kernel `amd_shared.h`](https://github.com/torvalds/linux/blob/master/drivers/gpu/drm/amd/include/amd_shared.h): `DC_DEBUG_MASK` bit definitions
