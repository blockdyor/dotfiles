#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="$REPO_DIR/packages"
mkdir -p "$PKG_DIR"

# Filter out stock Omarchy packages, hardware drivers, and OS base packages so
# pkglist-official.txt stays portable across desktops and laptops (AMD/Intel).
ignore_file="$(mktemp)"
trap 'rm -f "$ignore_file"' EXIT

{
  if compgen -G "/usr/share/omarchy/install/omarchy-*.packages" >/dev/null; then
    grep -hvE '^\s*(#|$)' /usr/share/omarchy/install/omarchy-*.packages
  fi
  cat <<'EOF'
amd-ucode
base
btrfs-progs
efibootmgr
gst-plugin-pipewire
hypridle
intel-ucode
libpulse
limine
linux
linux-firmware
linux-headers
linux-omarchy
linux-omarchy-headers
mkinitcpio
omarchy
omarchy-keyring
omarchy-settings
owe-lockfeed
pipewire
pipewire-alsa
pipewire-jack
pipewire-pulse
sddm
sudo
udiskie
xorg-xsetroot
zram-generator
EOF
} | sort -u > "$ignore_file"

comm -23 <(pacman -Qqen | sort) "$ignore_file" > "$PKG_DIR/pkglist-official.txt"
pacman -Qqem | sort > "$PKG_DIR/pkglist-aur.txt"

: > "$PKG_DIR/omarchy-plugins.txt"
if [[ -d "$HOME/.config/omarchy/plugins" ]]; then
  for d in "$HOME/.config/omarchy/plugins"/*/; do
    [[ -d "$d/.git" ]] || continue
    url=$(git -C "$d" remote get-url origin 2>/dev/null || true)
    [[ -n "$url" ]] && echo "$url" >> "$PKG_DIR/omarchy-plugins.txt"
  done
  sort -u -o "$PKG_DIR/omarchy-plugins.txt" "$PKG_DIR/omarchy-plugins.txt"
fi

: > "$PKG_DIR/flatpaks.txt"
if command -v flatpak >/dev/null 2>&1; then
  while IFS=$'\t' read -r app origin install; do
    [[ -z "$app" ]] && continue
    if [[ "$origin" == *-origin ]]; then
      url="$(flatpak remotes "--$install" --columns=name,url 2>/dev/null | awk -F'\t' -v r="$origin" '$1 == r { print $2; exit }')"
      if [[ -n "$url" ]]; then
        echo "$install --from ${url%/}/${app}.flatpakref" >> "$PKG_DIR/flatpaks.txt"
        continue
      fi
    fi
    echo "$install $origin $app" >> "$PKG_DIR/flatpaks.txt"
  done < <(flatpak list --app --columns=application,origin,installation 2>/dev/null)
  sort -u -o "$PKG_DIR/flatpaks.txt" "$PKG_DIR/flatpaks.txt"
fi

echo "Updated:"
wc -l "$PKG_DIR/pkglist-official.txt" "$PKG_DIR/pkglist-aur.txt" "$PKG_DIR/omarchy-plugins.txt" "$PKG_DIR/flatpaks.txt"
