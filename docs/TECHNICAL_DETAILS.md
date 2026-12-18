# Technical Details

Background for the [README](../README.md): root cause, evidence status, and workarounds that were removed. Revision 1.3, December 2026.

## Root Cause

Best current understanding of the DCN 3.5 display issue (Strix Point, Gorgon Point, Linux 7.0+):

| Failure mode | Status | Notes |
|--------------|--------|-------|
| **Panel Self Refresh (PSR) fails to resume the display pipeline** | Confirmed mitigation (`0x10`) | Causes freeze or black screen. |
| **Panel Replay fails to resume the eDP panel** | Reported (`0x400`) | Seen on Gorgon Point (Ryzen AI 9 465) and in Framework KB reports. `replay_state` stuck in the debugfs output. |
| DMCUB firmware hang during PSR transitions | Reported, no upstream fix | `flip_done timed out` and `DMCUB error` in `dmesg` (drm/amd #4141). |
| DMCUB hang from audio power events | Suspected, unconfirmed | Earlier hypothesis, not reproduced. |
| Scatter-Gather allocation failure | Suspected, unconfirmed | Can show as "negative allocation" errors in GNOME/Wayland. |

Typical symptoms: the screen stays on a stale frame, the mouse cursor may still move, and the rest of the system keeps running (SSH and TTYs still work). It often happens right after resume, during video playback, or on static content.

## Mask Bits

From the kernel's `enum DC_DEBUG_MASK` in `amd_shared.h`:

| Bit | Value | Constant | Effect |
|-----|-------|----------|--------|
| 4 | `0x10` | `DC_DISABLE_PSR` | Disables PSR v1 and PSR-SU |
| 9 | `0x200` | `DC_DISABLE_PSR_SU` | Disables PSR Selective Update |
| 10 | `0x400` | `DC_DISABLE_REPLAY` | Disables Panel Replay |
| 1 | `0x2` | `DC_DISABLE_STUTTER` | Disables memory stutter (escalation only) |

The fix uses `0x410` (PSR + Replay). Earlier versions of this repo used `0x10` only, which leaves Panel Replay active.

## Parameter Status

| Setting | Status | Reason |
|---------|--------|--------|
| `amdgpu.dcdebugmask=0x410` | **Required** (applied by script) | Covers PSR and Panel Replay. Reported to fix freezes on Strix Point and Gorgon Point. |
| `amdgpu.dcdebugmask=0x412` | Escalation | Adds memory stutter disable if freezes persist. |
| BIOS UMA Frame Buffer 4GB/8GB | Optional | Common community suggestion. Not verified as required. |
| `snd_hda_intel power_save=0` | Unverified | The link to VCN timeouts is a correlation, not proven. Not checked by `check-gpu-stability.sh`. |

Power cost: PSR and Panel Replay save a small amount of panel power. Reports describe the cost as minor (around 0.1–0.3 W on the panel) and accepted as the trade-off.

## Deprecated Workarounds

These are no longer recommended and are not applied by the scripts.

| Workaround | Why it was dropped | Sources |
|------------|--------------------|---------|
| `amdgpu.sg_display=0` | AMD developers advise against it. Can cause framebuffer pin failures and blank displays under memory pressure or limited carveout. Not a root-cause fix. | [AMD statement (Framework #71364)](https://community.frame.work/t/amd-gpu-mes-timeouts-causing-system-hangs-on-framework-laptop-13-amd-ai-300-series/71364/6), [AMD patch (2023)](https://lists.freedesktop.org/archives/amd-gfx/2023-February/089442.html), [AMD GitLab #4881](https://gitlab.freedesktop.org/drm/amd/-/issues/4881) |
| Scatter-Gather display disable (community variant of the above) | Flicker fixes were reported, but the real issues were addressed by kernel patches. Causes memory-pressure problems. | [AMD GitLab #4881](https://gitlab.freedesktop.org/drm/amd/-/issues/4881) |
| `snd_hda_intel power_save=0` | Link to VCN timeouts unverified. VCN issues were fixed by a register read-back kernel patch and firmware updates. | [Framework #71364](https://community.frame.work/t/71364), [Ubuntu Bug #2163311](https://bugs.launchpad.net/ubuntu/+source/linux-hwe-7.0/+bug/2163311) |
| `amdgpu.gpu_recovery=1` | Built into modern kernels. Does not address the root cause. | Kernel defaults |
| `amdgpu.dc=0` | Disables the whole Display Core, too broad. Used as a last resort in some reports. | [Nur Azhar](https://nurazhar.com/amdgpu-dmcub-black-screen-psr-fix) |
| TuneD profile patching | Adds maintenance overhead with no verified benefit. The uninstaller still removes profiles left by older versions. | Community guides |

## Related Reports

- [drm/amd #4141](https://gitlab.freedesktop.org/drm/amd/-/issues/4141): DMCUB hangs across kernels 6.12 to 6.18 (Framework)
- [Omarchy #20631](https://github.com/omacom/omarchy/issues/20631): Zenbook S16 Panel Replay freeze, `0x400` workaround
- [Framework KB: PSR flicker workaround](https://knowledgebase.frame.work/psr-display-flicker-workaround-for-linux-SJTKb7VMl): Panel Replay, `0x410`
- [ROCm/TheRock #1264](https://github.com/ROCm/TheRock/issues/1264): Radeon 890M (gfx1103) hangs during compute and encode
- [Ubuntu Bug #2167096](https://bugs.launchpad.net/ubuntu/+source/linux-hwe-7.0/+bug/2167096): DCN 3.5 GPU hangs
- [GNOME Shell #3515](https://gitlab.gnome.org/GNOME/gnome-shell/-/work_items/3515): Wayland buffer allocation errors

## Open Questions

- Gorgon Point (400 series) and Strix Halo are not verified on this repo's test system.
- The upstream PSR/DMCUB fix is still under review. The `page_flip_timeout()` patch was proposed in February 2026.
- Whether PSR-SU needs to be disabled separately on panels that negotiate PSR-SU instead of Replay. `0x410` already disables PSR (including SU) through bit `0x10`.
