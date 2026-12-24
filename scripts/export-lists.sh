#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="$REPO_DIR/packages"
mkdir -p "$PKG_DIR"

# Filter out stock Omarchy packages, hardware drivers, and OS base packages so
# pkglist-official.txt stays portable across desktops and laptops (AMD/Intel).
export LC_ALL=C
stage=$(mktemp -d "$PKG_DIR/.export.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
ignore_file="$stage/ignore"

{
  if compgen -G "/usr/share/omarchy/install/omarchy-*.packages" >/dev/null; then
    grep -hvE '^\s*(#|$)' /usr/share/omarchy/install/omarchy-*.packages
  fi
  cat "$PKG_DIR/pkglist-thinkpad.txt"
  cat <<'EOF'
amd-ucode
base
btrfs-progs
efibootmgr
gst-plugin-pipewire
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

# Process substitutions hide failed queries from set -e. Check each producer first.
pacman -Qqen | sort -u > "$stage/official"
comm -23 "$stage/official" "$ignore_file" > "$stage/pkglist-official.txt"
# ArtCraft installs local packages that pacman describes as foreign.
pacman -Qqem | awk '!/^ai[.]storyteller[.]/' | sort -u > "$stage/pkglist-aur.txt"

plugins="$stage/omarchy-plugins.txt"
: > "$plugins"
for d in "$HOME/.config/omarchy/plugins"/*/; do
  [[ -e "$d/.git" ]] || continue
  url=$(git -C "$d" remote get-url origin)
  if [[ ! $url =~ ^https://[a-zA-Z0-9.-]+/[a-zA-Z0-9_./-]+$ ]]; then
    echo "Expected a public HTTPS plugin URL in $d. Lists unchanged." >&2
    exit 1
  fi
  echo "$url" >> "$plugins"
done
sort -u -o "$plugins" "$plugins"

flatpaks="$stage/flatpaks.txt"
: > "$flatpaks"
flatpak list --app --columns=application,origin,installation > "$stage/apps"
while IFS=$'\t' read -r app origin install; do
  [[ -n "$app" ]] || continue
  [[ $install == user || $install == system ]] || exit 1
  if [[ "$origin" == *-origin ]]; then
    url=$(flatpak remotes "--$install" --columns=name,url | awk -F'\t' -v r="$origin" '$1 == r { print $2 }')
    [[ $url =~ ^https://[a-zA-Z0-9./_-]+$ ]] || exit 1
    echo "$install --from ${url%/}/${app}.flatpakref" >> "$flatpaks"
  else
    echo "$install $origin $app" >> "$flatpaks"
  fi
done < "$stage/apps"
sort -u -o "$flatpaks" "$flatpaks"

lists=(pkglist-official.txt pkglist-aur.txt omarchy-plugins.txt flatpaks.txt)
for name in "${lists[@]}"; do
  if [[ ! -s "$stage/$name" && -s "$PKG_DIR/$name" ]]; then
    echo "Refusing to empty $name. Check installed apps or clear the file manually." >&2
    exit 1
  fi
done
for name in "${lists[@]}"; do
  mv -f -- "$stage/$name" "$PKG_DIR/$name"
  wc -l "$PKG_DIR/$name"
done
