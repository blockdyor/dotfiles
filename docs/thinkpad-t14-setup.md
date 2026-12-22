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
   Required to boot the Omarchy installer ISO. *(Optional to re-enable after installation — see [Section 6](#6-optional-laptop-security).)*
2. **Config → Power**
   - Intel Lunar Lake (`258V`) is S0ix (`s2idle`) only — there is no S3 (`deep`) or `Sleep State` option in BIOS.
   - Verify **CPU Power Management** is `Enable`, **Charge in Battery Mode** (Always On USB) is `Disable`, and **Wake on LAN** is `Disable` or `ACOnly`.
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

Follow the [README](../README.md) with `profile=thinkpad` on `main`. Install packages before optional setup to include hypridle and enable rounded corners.

## 5. Check the ThinkPad profile

The profile sets the internal display to 1.25 scale, enables natural scrolling, adjusts trackpad speed and uses a transparent bar. Omarchy handles the 5-minute screensaver and 10-minute lock. Hypridle adds `suspend-then-hibernate` (falling back to `suspend`) after 30 minutes. Test the lid on battery and external power. A connected USB-C hub can change how logind detects power.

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

### Hibernation (`suspend-then-hibernate`) & Sleep Wakeup Tuning
Lunar Lake (`s2idle`) draws ~0.25–0.45%/hr in deepest `S0i2.2` sleep. To drop overnight and multi-day drain to ~0%, enable encrypted Btrfs hibernation (Omarchy handles the `/swap/swapfile`, `resume` initramfs hook, `rtc_cmos.use_acpi_alarm=1`, and UKI rebuild) and transition from `s2idle` to hibernate after 2 hours:
```bash
# 1. Create encrypted Btrfs /swap/swapfile, resume hook, and ACPI RTC alarm
omarchy hibernation setup

# 2. Hibernate automatically after 2 hours in s2idle
sudo mkdir -p /etc/systemd/sleep.conf.d /etc/systemd/logind.conf.d
sudo tee /etc/systemd/sleep.conf.d/10-suspend-then-hibernate.conf <<'EOF'
[Sleep]
HibernateDelaySec=2h
EOF
sudo tee /etc/systemd/logind.conf.d/40-suspend-then-hibernate.conf <<'EOF'
[Login]
HandleLidSwitch=suspend-then-hibernate
EOF

# 3. Disable unused Ethernet (GLAN) ACPI wakeup (keep AWAC enabled for RTC wake)
sudo tee /etc/udev/rules.d/90-thinkpad-disable-wakeups.rules <<'EOF'
# Prevent unused Intel Ethernet (GLAN) from waking ThinkPad T14 during s2idle
ACTION=="add|change", SUBSYSTEM=="pci", KERNEL=="0000:00:1f.6", ATTR{power/wakeup}="disabled"
EOF
sudo udevadm control --reload-rules && sudo udevadm trigger --subsystem-match=pci --sysname-match=0000:00:1f.6
```
Reboot once after running `omarchy hibernation setup` so the new initramfs and kernel parameters activate. Waking within the first 2 hours is instant (`s2idle`); waking after hibernation prompts for the LUKS passphrase and restores your full session.

### YubiKey GPG Signing & GitHub CLI (Never Store Private Keys in Git)
- Enable smartcard support: `sudo systemctl enable --now pcscd.socket`
- Import your public key (`curl -s https://github.com/blockdyor.gpg | gpg --import` or via Kleopatra), verify the full fingerprint against your own record, then open **Kleopatra → Smartcards** (or run `gpg --card-status`) with the YubiKey plugged in to auto-generate stubs.
- Authenticate GitHub CLI over HTTPS: `gh auth login`
- Copy your KeePassXC database and pair Syncthing with your desktop.
- Transfer AI coding-agent logins cleanly over SSH without exposing tokens in Git:
  ```bash
  omarchy agent account copy <ssh-host>
  ```

### Optional Laptop Security
- **Opportunistic DNS-over-TLS:** Add `/etc/systemd/resolved.conf.d/10-dot.conf` with `[Resolve]` / `DNSOverTLS=opportunistic` so local home LAN DNS still works while public Wi-Fi / fallback DNS encrypts queries automatically.
- **Secure Boot:** Optionally re-enable after installation with:
  ```bash
  omarchy setup security secure boot
  ```
  *Trade-off:* Enabling Secure Boot switches the bootloader from Limine to `systemd-boot`, which removes Limine's bootable Btrfs snapshot menu.

---

## 7. Sync shared updates

Follow [Everyday use](../README.md#everyday-use) on `main` with `profile=thinkpad`. Keep trackpad and display edits under `profiles/thinkpad/`.
