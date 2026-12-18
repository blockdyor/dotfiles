#!/usr/bin/env bash
set -euo pipefail

# Desktop-only setup for this machine's internal WD Blue SATA HDD and external
# ICY BOX IB-RD3620 USB RAID 0 enclosure (not needed on laptops).
# - Installs /etc/udev/rules.d/90-hdd-tuning.rules (BFQ scheduler for spinning
#   HDDs, 4096 KiB readahead, and suspend/wake/shutdown spin-down for ICY BOX)
# - Adds /mnt/wd-blue and /mnt/icy-box to /etc/fstab if those UUIDs are present

config="$HOME/.config/dotfiles"
WD_BLUE_UUID=$(<"$config/wd-blue-uuid")
ICY_BOX_UUID=$(<"$config/icy-box-uuid")
for uuid in "$WD_BLUE_UUID" "$ICY_BOX_UUID"; do
  if [[ ! $uuid =~ ^[[:xdigit:]]{8}(-[[:xdigit:]]{4}){3}-[[:xdigit:]]{12}$ ]]; then
    echo "Expected valid filesystem UUIDs in $config/{wd-blue,icy-box}-uuid" >&2
    exit 1
  fi
done
if ! blkid -U "$WD_BLUE_UUID" >/dev/null && ! blkid -U "$ICY_BOX_UUID" >/dev/null; then
  echo "Neither configured drive is present. Skipping desktop tuning."
  exit 0
fi

run_privileged() {
  if (( EUID == 0 )); then
    "$@"
  else
    sudo "$@"
  fi
}

echo "Installing /etc/udev/rules.d/90-hdd-tuning.rules..."
run_privileged tee /etc/udev/rules.d/90-hdd-tuning.rules >/dev/null <<'EOF'
# Use BFQ scheduler on spinning HDDs (keeps desktop responsive under heavy writes)
ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"

# Increase sequential readahead on ICY BOX IB-RD3620 hardware RAID 0 enclosure
ACTION=="add|change", SUBSYSTEM=="block", KERNEL=="sd[a-z]", ATTRS{idVendor}=="152d", ATTRS{idProduct}=="0569", ATTR{bdi/read_ahead_kb}="4096"

# Cleanly spin down ICY BOX IB-RD3620 RAID enclosure on system suspend/shutdown and spin up on wake
ACTION=="add|change", SUBSYSTEM=="scsi_disk", ATTRS{idVendor}=="152d", ATTRS{idProduct}=="0569", ATTR{manage_system_start_stop}="1", ATTR{manage_shutdown}="1", ATTR{allow_restart}="1"
EOF

run_privileged udevadm control --reload-rules
run_privileged udevadm trigger --subsystem-match=block --action=change
run_privileged udevadm trigger --subsystem-match=scsi_disk --action=change

# Prevent AMD Vega 10 HDMI/DisplayPort audio dropouts after idle silence
if [[ -n $(lspci -d 1002:aaf8 2>/dev/null) ]]; then
  echo "Configuring AMD Vega HDMI audio keep-alive (/etc/modprobe.d + udev)..."
  run_privileged tee /etc/modprobe.d/90-amd-hdmi-audio.conf >/dev/null <<'EOF'
# Prevent AMD Vega HDMI/DisplayPort audio dropouts after idle silence
options snd_hda_intel power_save=0 power_save_controller=N
EOF
  run_privileged tee /etc/udev/rules.d/90-amd-hdmi-audio.rules >/dev/null <<'EOF'
# Keep AMD Vega 10 HDMI Audio (1002:aaf8) out of PCI runtime suspend
ACTION=="add|change", SUBSYSTEM=="pci", ATTR{vendor}=="0x1002", ATTR{device}=="0xaaf8", ATTR{power/control}="on"
EOF
  run_privileged udevadm control --reload-rules
fi

fstab_changed=0

if blkid -U "$WD_BLUE_UUID" >/dev/null 2>&1; then
  run_privileged install -d -m 0755 /mnt/wd-blue
  if ! grep -q "$WD_BLUE_UUID" /etc/fstab; then
    printf '\n# Western Digital Caviar Blue 320GB internal SATA HDD\nUUID=%s\t/mnt/wd-blue\text4\tdefaults,noatime,commit=60,nofail,x-systemd.automount,x-systemd.device-timeout=5,x-gvfs-show,x-gvfs-name=WD%%20Blue\t0 2\n' "$WD_BLUE_UUID" | run_privileged tee -a /etc/fstab >/dev/null
    fstab_changed=1
  fi
else
  echo "WD Blue ($WD_BLUE_UUID) not detected on this machine; skipping /mnt/wd-blue."
fi

if blkid -U "$ICY_BOX_UUID" >/dev/null 2>&1; then
  run_privileged install -d -m 0755 /mnt/icy-box
  if ! grep -q "$ICY_BOX_UUID" /etc/fstab; then
    printf '\n# ICY BOX IB-RD3620 external USB RAID 0\nUUID=%s\t/mnt/icy-box\text4\tdefaults,noatime,nofail,x-systemd.automount,x-systemd.device-timeout=5,x-gvfs-show,x-gvfs-name=ICY%%20BOX\t0 2\n' "$ICY_BOX_UUID" | run_privileged tee -a /etc/fstab >/dev/null
    fstab_changed=1
  fi
else
  echo "ICY BOX ($ICY_BOX_UUID) not detected on this machine; skipping /mnt/icy-box."
fi

if (( fstab_changed == 1 )); then
  run_privileged systemctl daemon-reload
  run_privileged systemctl restart 'mnt-wd\x2dblue.automount' 'mnt-icy\x2dbox.automount' 2>/dev/null || true
fi

# Desktop-only: point XDG Downloads, ~/Downloads, and Hylki Flatpak to ICY BOX
if blkid -U "$ICY_BOX_UUID" >/dev/null 2>&1; then
  ICY_DOWNLOADS="/mnt/icy-box/downloads"
  # Trigger the automount, then verify the filesystem before moving user data.
  ls -d /mnt/icy-box/. >/dev/null
  if [[ $(findmnt -rn -T /mnt/icy-box -o UUID) != "$ICY_BOX_UUID" ]]; then
    echo "Unexpected filesystem at /mnt/icy-box. Downloads unchanged." >&2
    exit 1
  fi
  mkdir -p "$ICY_DOWNLOADS"
  if command -v xdg-user-dirs-update >/dev/null 2>&1; then
    xdg-user-dirs-update --set DOWNLOAD "$ICY_DOWNLOADS"
  fi
  if [[ -L "$HOME/Downloads" ]]; then
    if [[ "$(readlink -f "$HOME/Downloads")" != "$ICY_DOWNLOADS" ]]; then
      ln -sfn "$ICY_DOWNLOADS" "$HOME/Downloads"
    fi
  elif [[ -d "$HOME/Downloads" ]]; then
    shopt -s dotglob nullglob
    existing=("$HOME/Downloads"/*)
    if (( ${#existing[@]} > 0 )); then
      mv -n "${existing[@]}" "$ICY_DOWNLOADS/"
    fi
    shopt -u dotglob nullglob
    rmdir "$HOME/Downloads" && ln -s "$ICY_DOWNLOADS" "$HOME/Downloads"
  elif [[ ! -e "$HOME/Downloads" ]]; then
    ln -s "$ICY_DOWNLOADS" "$HOME/Downloads"
  fi
  if command -v flatpak >/dev/null 2>&1 && flatpak info --user co.hyprlab.Hylki >/dev/null 2>&1; then
    flatpak override --user --filesystem="$ICY_DOWNLOADS" co.hyprlab.Hylki
  fi
  if [[ -f "$HOME/.config/zapfast/settings.json" ]] && command -v python3 >/dev/null 2>&1; then
    python3 - "$HOME/.config/zapfast/settings.json" "$ICY_DOWNLOADS" <<'PY'
import json, sys
p, target = sys.argv[1], sys.argv[2]
with open(p, "r") as f:
    d = json.load(f)
if d.get("download_folder") != target:
    d["download_folder"] = target
    with open(p, "w") as f:
        json.dump(d, f, indent=2)
        f.write("\n")
PY
  fi
fi

echo "Desktop drive setup complete."
