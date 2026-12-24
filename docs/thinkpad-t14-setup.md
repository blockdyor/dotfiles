# ThinkPad T14 (Lunar Lake) — Omarchy Setup Guide

Step-by-step checklist for installing [Omarchy](https://omarchy.org/) and restoring this dotfiles repository on a **Lenovo ThinkPad T14** (`Intel Core Ultra 7 258V` / `Arc 140V` / `32 GB LPDDR5X` / `512 GB NVMe` / `14" 1920×1200` / Italian keyboard / no fingerprint or smart card reader).

---

## 1. Create the Omarchy Bootable USB (from Existing Omarchy Machine)

No Rufus or Balena Etcher needed — use either:

- **GUI (`gnome-disks`):** Open **Disks**, select the USB stick (double-check it is not an internal/backup drive), click **`⋮` → Restore Disk Image…**, choose `omarchy.iso`, and click **Start Restoring**.
- **Terminal (`dd`):**
  ```bash
  lsblk -o NAME,SIZE,MODEL,TRAN
  sudo dd if=/path/to/omarchy.iso of=/dev/sdX bs=4M status=progress oflag=sync
  ```
  *(Replace `/dev/sdX` with the whole USB drive device, not a partition like `sdX1`.)*

---

## 2. BIOS Setup (Before Installing)

Power on the ThinkPad and press **`F1`** at the Lenovo logo to enter BIOS:

1. **Security → Secure Boot → `Off`**
   Required to boot the Omarchy installer ISO. *(Optional to re-enable after installation — see [Optional Laptop Security](#optional-laptop-security).)*
2. **Config → Power**
   - Intel Lunar Lake (`258V`) is S0ix (`s2idle`) only — there is no S3 (`deep`) or `Sleep State` option in BIOS.
   - Verify **CPU Power Management** is `Enable`, **Charge in Battery Mode** (Always On USB) is `Disable`, and **Wake on LAN** / **Wake on LAN from Dock** are `Disable` (or `ACOnly`) if you don't use wired Wake-on-LAN.
3. **Config → Storage**
   Keep **NVMe / AHCI** (ensure any Intel VMD / RAID mode is disabled so Linux detects the NVMe directly).
4. **Config → Keyboard/Mouse** *(optional preference)*
   - Toggle **F1–F12 as Primary Function** if you want standard F-keys without holding `Fn`.
   - Check **Fn and Ctrl Key swap** if desired.
5. Press **`F10`** to Save & Exit.
6. Plug in the Omarchy USB stick and press **`F12`** at the Lenovo logo to open the one-time boot menu and boot the USB.

> **Note on BIOS updates:** You do not need to boot into Windows first just to update firmware. Lenovo publishes ThinkPad BIOS, EC, and NVMe updates directly to Linux via `fwupdmgr` (LVFS).

---

## 3. During Omarchy Installation

- **Keyboard layout:** Select **Italian (`it`)**.
- **Disk & encryption:** Full disk wipe with **LUKS encryption + Btrfs** (Omarchy default — protects the laptop if lost/stolen and enables Btrfs snapshots + automatic monthly `btrfs-scrub`).
- **Network:** Connect to Wi-Fi during install (Intel Wi-Fi 7 `BE201` works out of the box on Omarchy's kernel).
- **Hardware drivers:** Let the installer configure the **Intel Lunar Lake** stack (`vulkan-intel`, `intel-media-driver`, `vpl-gpu-rt`, `sof-firmware`, `thermald`). `packages/pkglist-official.txt` excludes desktop/AMD drivers so it stays hardware-agnostic.

---

## 4. Restore the ThinkPad

Follow the [README](../README.md) with `profile=thinkpad` on `main`. Run the [package installer](../README.md#optional-setup) for Hypridle and Tailscale. Optional setup enables rounded corners.

## 5. Check the ThinkPad profile

The profile sets the internal display to 1.25 scale, enables natural scrolling, adjusts trackpad speed and uses a transparent bar. Omarchy handles the 5-minute screensaver and 10-minute lock. Hypridle adds suspend after 30 minutes. Log out and back in after installation. Check that the linked layout has `screensaver=300` and `lock=600`, and that Hypridle is running. If the timers differ, check the [private layout](../README.md#private-settings) before relying on automatic locking.

```bash
readlink -f ~/.config/omarchy/shell.json
jq '.idle' ~/.config/omarchy/shell.json
pgrep -ax hypridle
```

Test the lid on battery and external power. A connected USB-C hub can change how logind detects power.

```bash
omarchy powerprofiles set battery power-saver
omarchy powerprofiles set ac balanced
hyprctl reload && hyprctl configerrors
```

## 6. Firmware, Battery Health & Security Extras

### Update Lenovo BIOS & Firmware (LVFS)
```bash
fwupdmgr refresh
fwupdmgr get-updates
fwupdmgr update
```

### Battery Charge Thresholds (Recommended if Often Plugged In)
ThinkPads support hardware battery charge limits in Linux (`thinkpad_acpi`). Capping charge at **80%** (starting recharge at **75%**) significantly extends the 57 Wh battery lifespan:
```bash
# Persist across reboots via udev rule (/etc/udev/rules.d/90-thinkpad-battery-threshold.rules)
sudo tee /etc/udev/rules.d/90-thinkpad-battery-threshold.rules <<'EOF'
# Lenovo ThinkPad T14 battery charge thresholds (75% start, 80% stop)
ACTION=="add|change", SUBSYSTEM=="power_supply", KERNEL=="BAT0", ATTR{charge_control_start_threshold}="75", ATTR{charge_control_end_threshold}="80"
EOF
sudo udevadm control --reload-rules && sudo udevadm trigger --subsystem-match=power_supply
```
- **USB-C charging LED stays orange at 80%:** Normal ThinkPad EC behavior—the LED only turns white above ~90%, even after charging has stopped (`BAT0/status` = `Not charging`).
- **Traveling:** Temporarily raise to 100% with `echo 100 | sudo tee /sys/class/power_supply/BAT0/charge_control_end_threshold`.

### Sleep Wakeup Tuning (Optional)
If wired Ethernet wakes this laptop, verify the controller address with `lspci` before disabling its wake capability on this machine.
```bash
sudo tee /etc/udev/rules.d/90-thinkpad-disable-wakeups.rules <<'EOF'
# Prevent unused Intel Ethernet (GLAN) from waking ThinkPad T14 during s2idle
ACTION=="add|change", SUBSYSTEM=="pci", KERNEL=="0000:00:1f.6", ATTR{power/wakeup}="disabled"
EOF
sudo udevadm control --reload-rules && sudo udevadm trigger --subsystem-match=pci --sysname-match=0000:00:1f.6
```
*(For overnight or multi-day gaps with 0% drain, shut down instead of hibernating — cold boot on NVMe is fast and avoids double LUKS + lock-screen prompts.)*

### Git signing

For either computer with the YubiKey, keep the private key on the device.
- Enable smartcard support: `sudo systemctl enable --now pcscd.socket`
- Import your public key (`curl -s https://github.com/blockdyor.gpg | gpg --import` or via Kleopatra), verify the full fingerprint against your own record, then open **Kleopatra → Smartcards** (or run `gpg --card-status`) with the YubiKey plugged in to auto-generate stubs.
- Authenticate GitHub CLI over HTTPS: `gh auth login`
- Copy your KeePassXC database and pair Syncthing with your desktop.
- To copy agent accounts, run this on the source machine with the trusted destination SSH host.
  ```bash
  read -r -p "Destination SSH host: " host
  omarchy agent account copy "$host"
  ```

### Optional Laptop Security
- **Opportunistic DNS-over-TLS:** Add `/etc/systemd/resolved.conf.d/10-dot.conf` with `[Resolve]` / `DNSOverTLS=opportunistic` to try encrypted DNS when available. This mode permits fallback to unencrypted DNS.
- **Secure Boot:** Optionally re-enable after installation with:
  ```bash
  omarchy setup security secure boot
  ```
  *Trade-off:* Enabling Secure Boot switches the bootloader from Limine to `systemd-boot`, which removes Limine's bootable Btrfs snapshot menu.

---

## 7. Sync shared updates

Follow [Sync changes](../README.md#sync-changes) on `main` with `profile=thinkpad`. Keep trackpad and display edits under `profiles/thinkpad/`.
