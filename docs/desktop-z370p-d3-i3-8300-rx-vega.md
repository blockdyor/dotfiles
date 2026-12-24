# Desktop (Gigabyte Z370P D3 · Intel i3-8300 · AMD RX Vega) — Omarchy Setup Guide

Hardware-specific BIOS, installation, and restore guide for this desktop running [Omarchy](https://omarchy.org/) on the `main` branch of this repository.

---

## Hardware Profile

| Component | Specification |
|-----------|---------------|
| **Motherboard** | Gigabyte `Z370P D3` (`Z370P D3-CF`, BIOS `F15a`) |
| **CPU** | Intel Core `i3-8300` (4C/4T, 3.70 GHz, `intel_pstate`) |
| **RAM** | 16 GiB DDR4-2400 Dual Channel (2×8 GiB Crucial Ballistix: `BLS8G4D26BFSEK` + `BLS8G4D240FSE`) |
| **GPU** | MSI AMD Radeon `RX Vega 56/64` (8 GiB HBM2, PCIe 3.0 x16, ReBAR active, VA-API H.264/HEVC) |
| **Display** | MSI `MAG272CQR` 2560×1440 @ 144 Hz (`143.97 Hz` recommended over DP 1.2; VA panel, monitor headphone jack) |
| **Root SSD** | Samsung 970 NVMe (PCIe 3.0 x4, LUKS + Btrfs `zstd:1,noatime,ssd`) |
| **Internal HDD** | Western Digital Caviar Blue 320 GB SATA (`WD Blue`, `ext4`, `/mnt/wd-blue`) |
| **External RAID** | ICY BOX `IB-RD3620` USB 3.0 Hardware RAID 0 (`152d:0569`, `ICY BOX`, `ext4`, `/mnt/icy-box`) |

---

## 1. BIOS Setup (Gigabyte Z370P D3)

Press **`Del`** at boot to enter BIOS (or run `omarchy system firmware` from Linux; **`F12`** opens the one-time boot menu):

- **BIOS → Secure Boot → `Disabled`**
  Required for the Omarchy USB installer and to keep Limine's bootable Btrfs snapshot menu.
- **Peripherals → Above 4G Decoding → `Enabled`** and **Re-Size BAR Support → `Auto`/`Enabled`**
  Exposes the full 8 GiB HBM2 VRAM to the CPU on RX Vega.
- **Peripherals → SATA Configuration → `AHCI`**
  Ensure SATA is in AHCI mode (not RAID/RST) so Linux sees the internal WD Blue HDD directly.
- **M.I.T. → Memory:** `2400 MHz` Dual Channel (rated maximum for the `i3-8300` and the 2400 MT/s Crucial stick).
- **BIOS → Fast Boot → `Disabled`**
  Keeps `Del`/`F12` boot keys responsive every time.

### Quiet Fan Curve (**M.I.T. → Smart Fan 5 Settings**)
Linux's mainline `it87` driver does not expose this board's `IT8686E` Super I/O fan headers by default, so configuring curves in Smart Fan 5 is the cleanest permanent way to keep CPU and case fans quiet (works across BIOS, LUKS, Linux, and suspend/wake with zero extra software):

- Inspect live RPMs on **`CPU_FAN`** and **`SYS_FAN1`–`SYS_FAN3`** — any header spinning at 1400+ RPM while idle (~35–40°C) is the noise source.
- For each connected fan header:
  - **Fan Control Mode:** **`Auto`** (or **`Voltage`** for 3-pin DC fans, **`PWM`** for 4-pin fans — a 3-pin fan on a header forced to `PWM` runs at 100% nonstop).
  - **Fan Speed Control:** **`Silent`** (or **`Manual`** with a flat ~30–35% floor up to 55°C, ramping to ~75–85% at 75°C).
  - **Temperature Interval:** **`3`** (prevents fans from revving up/down on brief CPU spikes).
  - **Temperature Input (`SYS_FAN*` only):** **`System 1`** instead of `CPU` so case fans stay steady and quiet during short CPU bursts.
- Press **`F10`** to Save & Exit.

---

## 2. During Omarchy Installation

- **Disk & encryption:** Install onto the **Samsung 970 NVMe** with **LUKS encryption + Btrfs** (leave the internal `WD Blue` and external `ICY BOX` untouched/unplugged during install to avoid wiping data).
- **Drivers:** Omarchy automatically configures the open-source AMD stack (`amdgpu`, `mesa`, `vulkan-radeon`, VA-API hardware decode).

---

## 3. Restore the desktop

Follow the [fresh install or existing checkout upgrade](../README.md) with `profile=desktop`. Install packages before running optional setup so Hylki receives the renderer override. The drive helper runs separately.

## 4. Desktop-Only Hardware Tuning & Fixes

### Desktop drives

The [drive helper](../scripts/setup-desktop-drives.sh) updates udev and fstab. Review it and back up those settings first. Check `lsblk -f` and confirm that `~/.config/dotfiles/wd-blue-uuid` and `~/.config/dotfiles/icy-box-uuid` each contain the correct filesystem UUID on its own line. [Legacy migration](../README.md#legacy-migration) can recover both files.

Run the helper as your regular user. It requests sudo for system changes. By default Downloads stays in place.

```bash
cd ~/dotfiles
./scripts/setup-desktop-drives.sh
```

What this configures:
- **`/etc/udev/rules.d/90-hdd-tuning.rules`** *(named `90-*` so it runs after Omarchy's `60-omarchy-io-scheduler.rules`)*:
  - Forces **`bfq`** scheduler on spinning HDDs (`rotational==1`) while keeping the Samsung 970 NVMe on **`kyber`**.
  - Sets `read_ahead_kb=4096` and clean suspend/wake/shutdown spin-down (`manage_system_start_stop=1`, `manage_shutdown=1`, `allow_restart=1`) for the **ICY BOX `152d:0569`** USB RAID 0 enclosure.
- **`/etc/fstab` automounts:** Mounts `/mnt/wd-blue` and `/mnt/icy-box` on demand (`noatime,nofail,x-systemd.automount,x-gvfs-show`) so boot never stalls if the USB RAID is unplugged.
- **AMD Vega DisplayPort/HDMI audio dropout fix:**
  - Installs `/etc/modprobe.d/90-amd-hdmi-audio.conf` (`options snd_hda_intel power_save=0 power_save_controller=N`) and `/etc/udev/rules.d/90-amd-hdmi-audio.rules` (`power/control="on"` for `1002:aaf8`).
  - Paired with `~/.config/wireplumber/wireplumber.conf.d/51-amd-hdmi-no-suspend.conf` (`session.suspend-timeout-seconds = 0`, installed by `restore.sh --profile desktop --setup`), this stops audio from dropping out on the MSI monitor's headphone jack after idle silence.

### Optional Downloads redirection

Close apps writing to Downloads and back up the directory. Connect the ICY BOX, check available space and resolve duplicate names in `/mnt/icy-box/downloads` first. The following command also runs the drive setup above.

```bash
cd ~/dotfiles
./scripts/setup-desktop-drives.sh --downloads
```

The helper checks the mounted UUID and rejects conflicting names, including hidden files. It copies and verifies the data before saving the original directory under `~/Downloads.backup-*/Downloads` and linking `~/Downloads`. It then updates XDG and, when available, Hylki permissions and ZapFast settings.

Check `readlink -f ~/Downloads` and `xdg-user-dir DOWNLOAD`. Both should report `/mnt/icy-box/downloads`. If interrupted, inspect both locations before retrying. To undo, save any new downloads, verify and unlink just the symlink, move the saved directory back, then restore the previous XDG, Hylki and ZapFast settings.

### AMD RX Vega GTK4 Renderer (`GSK_RENDERER=ngl`)
Applied by `./scripts/restore.sh --profile desktop --setup` whenever an AMD GPU (`0x1002`) is detected:
- Sets `export GSK_RENDERER=ngl` in `~/.config/uwsm/env.d/90-amd-vega.conf` and applies it to the `co.hyprlab.Hylki` Flatpak.
- Check Hylki for smoother scrolling after signing back in.

### MSI MAG272CQR Display Settings (144 Hz, VRR/FreeSync Off)
- This display showed brief black screens at 165 Hz. Select **2560×1440 at 143.97 Hz** in the top-bar Display widget. Check the active mode with `hyprctl monitors`. The selection is saved per machine.
- **Keep VRR / FreeSync disabled** to prevent fullscreen brightness flicker. The [desktop profile](../profiles/desktop/.config/hypr/monitors.lua) sets `misc.vrr = 0` in Hyprland. Turn off FreeSync separately in the monitor menu. Run `hyprctl getoption misc:vrr` to confirm Hyprland reports `int: 0`.

### Power profile
```bash
# Keep desktop CPU in performance mode
omarchy powerprofiles set ac performance
```

### Optional Syncthing rules for this LAN

Check the trusted interfaces and address ranges first. Narrow these examples to your network.

```bash
# Allow direct local LAN Syncthing sync/discovery through UFW (avoids slow public relays)
sudo ufw allow in from 192.168.0.0/16 to any port 22000 proto tcp comment 'Syncthing LAN'
sudo ufw allow in from 192.168.0.0/16 to any port 22000 proto udp comment 'Syncthing LAN QUIC'
sudo ufw allow in from 192.168.0.0/16 to any port 21027 proto udp comment 'Syncthing LAN discovery'
sudo ufw allow in from fe80::/10 to any port 22000 proto tcp comment 'Syncthing LAN v6'
sudo ufw allow in from fe80::/10 to any port 22000 proto udp comment 'Syncthing LAN QUIC v6'
sudo ufw allow in from fe80::/10 to any port 21027 proto udp comment 'Syncthing LAN discovery v6'
```

### Reload & Reboot
```bash
hyprctl reload && hyprctl configerrors && omarchy restart shell
```
*(Reboot once after running `setup-desktop-drives.sh` so `snd_hda_intel` picks up the modprobe options cleanly.)*

---

## 5. Quick Health & Verification Commands

```bash
# Verify I/O schedulers (nvme0n1 = kyber, sda/sdb = bfq)
grep . /sys/block/{nvme0n1,sda,sdb}/queue/scheduler 2>/dev/null

# Verify AMD Vega HDMI audio power saving is off (0 / N / on)
cat /sys/module/snd_hda_intel/parameters/power_save \
    /sys/module/snd_hda_intel/parameters/power_save_controller
for d in /sys/bus/pci/devices/*; do
  [[ "$(cat "$d/vendor" 2>/dev/null):$(cat "$d/device" 2>/dev/null)" == "0x1002:0xaaf8" ]] && echo "$d -> $(cat "$d/power/control")"
done

# Verify maintenance & integrity timers are active
systemctl list-timers paccache.timer fstrim.timer btrfs-scrub@-.timer --no-pager
systemctl --user list-timers dotfiles-maintenance.timer --no-pager

# Verify Btrfs chunk balance & health
btrfs filesystem df /
```
