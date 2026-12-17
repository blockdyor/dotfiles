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
2. **Config → Power → Sleep State → `Windows and Linux` (Modern Standby / S0ix)**
   Keep the default. Intel Lunar Lake (`258V`) is designed for S0ix modern standby and gets low idle power draw on Linux.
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

## 4. Restore Dotfiles & Applications (First Boot)

Open a terminal and clone the repo onto a dedicated `laptop` branch so laptop-only tweaks stay separate from `main`:

```bash
omarchy pkg add stow
git clone https://github.com/blockdyor/dotfiles.git ~/dotfiles
cd ~/dotfiles
git checkout -b laptop

# Replace stock Omarchy defaults with your saved configs and run restore.sh
stow --adopt hypr omarchy shell git terminals tools nvim webapps
git checkout -- .
./scripts/restore.sh
```

What `./scripts/restore.sh` automatically handles on the ThinkPad:
- **Runs:** enables `paccache.timer`, `fstrim.timer`, `btrfs-scrub@-.timer`, `dotfiles-maintenance.timer`, and `artcraft-mimes.path`; masks `omarchy-fcitx5.service` and `omarchy-browser-prewarm.service`; removes unwanted stock web apps; configures ArtCraft MIME entries.
- **Skips automatically:** AMD Vega desktop-only overrides (`GSK_RENDERER=ngl` and AMD HDMI audio keep-alive are guarded by PCI vendor `0x1002`), and desktop drive mounts (`setup-desktop-drives.sh` is never run automatically).

Next, drop unwanted stock apps and install your portable packages, plugins, and Flatpaks:

```bash
cd ~/dotfiles

# Drop unwanted stock Omarchy apps
xargs -a packages/pkglist-drop.txt omarchy pkg drop

# Install personal official Arch & Omarchy repo packages
xargs -a packages/pkglist-official.txt omarchy pkg add

# Install AUR packages
xargs -a packages/pkglist-aur.txt omarchy pkg aur add

# Install Omarchy shell plugins
while read -r url; do
  [[ -n "$url" ]] && omarchy plugin add "$url"
done < packages/omarchy-plugins.txt

# Install Flatpak apps (e.g., Hylki)
flatpak remote-add --if-not-exists --user flathub https://dl.flathub.org/repo/flathub.flatpakrepo
while read -r scope src ref; do
  [[ -n "$scope" ]] && flatpak install -y "--$scope" "$src" "$ref"
done < packages/flatpaks.txt
```

---

## 5. ThinkPad-Specific Post-Install Adjustments

Make these changes on your `laptop` branch and commit them locally (do not merge them back into `main`):

1. **Display scaling (`~/.config/hypr/monitors.lua`):**
   - Remove the desktop's 2560×1440@165Hz MSI monitor rule.
   - Set `scale = 1.2` or `1.25` for the 14" 1920×1200 panel (or leave unconfigured so Omarchy's Monitor panel manages it per machine).
2. **Idle, lock, and status bar (`~/.config/omarchy/shell.json`):**
   - Lower `idle.screensaver` (e.g., `300`) and `idle.lock` (e.g., `600`) from the desktop's `999999`.
   - Add `{"id": "omarchy.battery"}` to `bar.layout.right`.
   - Remove desktop-only bar widgets (e.g., `omarchy.mv7plus`).
3. **Touchpad & keyboard:**
   - Adjust touchpad scroll/gestures in `~/.config/hypr/input.lua`.
   - Verify keyboard layout with `omarchy setup keyboard`.
4. **Power profiles:**
   ```bash
   omarchy powerprofiles set battery power-saver
   omarchy powerprofiles set ac balanced
   ```
5. **Reload Hyprland and the Omarchy shell:**
   ```bash
   hyprctl reload && omarchy restart shell
   ```

---

## 6. Firmware, Battery Health & Security Extras

### Update Lenovo BIOS & Firmware (LVFS)
```bash
fwupdmgr refresh
fwupdmgr get-updates
fwupdmgr update
```

### Battery Charge Thresholds (Optional — Recommended if Often Plugged In)
ThinkPads support hardware battery charge limits in Linux (`thinkpad_acpi`). Capping charge at **80%** (starting recharge at **75%**) significantly extends the 57 Wh battery lifespan:
```bash
# Test live (resets on reboot unless persisted via udev/systemd)
echo 75 | sudo tee /sys/class/power_supply/BAT0/charge_control_start_threshold
echo 80 | sudo tee /sys/class/power_supply/BAT0/charge_control_end_threshold
```
*(When you need 100% before traveling, temporarily set `charge_control_end_threshold` to `100`.)*

### Transfer Private Data Securely (Never via Git)
- Copy `~/.ssh/` and `~/.gnupg/` securely (USB or encrypted LAN transfer) and verify permissions (`chmod 700 ~/.ssh ~/.gnupg`).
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

## 7. Keeping Desktop and Laptop in Sync Later

Whenever you push shared config updates from your desktop to `main`, pull them onto the ThinkPad's `laptop` branch with:

```bash
cd ~/dotfiles
git fetch origin
git rebase origin/main
stow -R hypr omarchy shell git terminals tools nvim webapps
gtk-update-icon-cache -f -t ~/.local/share/icons/hicolor
hyprctl reload && omarchy restart shell
```
