#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGES=(hypr omarchy shell git terminals tools nvim webapps)

if ! command -v stow >/dev/null 2>&1; then
  echo "Installing GNU Stow..."
  omarchy pkg add stow
fi

echo "Stowing packages: ${PACKAGES[*]}"
echo "Tip: If a fresh Omarchy install already has default files at these paths,"
echo "back them up first or run: stow --adopt <package> && git checkout -- ."
cd "$REPO_DIR"
stow -v "${PACKAGES[@]}"

if command -v gtk-update-icon-cache >/dev/null 2>&1 && [[ -d "$HOME/.local/share/icons/hicolor" ]]; then
  echo "Refreshing icon cache..."
  gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor" &>/dev/null || true
fi

if command -v omarchy >/dev/null 2>&1 && [[ -f "$HOME/.config/omarchy/backgrounds/black.png" ]]; then
  echo "Applying blank black wallpaper..."
  omarchy theme bg set "$HOME/.config/omarchy/backgrounds/black.png" >/dev/null 2>&1 || true
fi

# Remove stock Superwhisper dictation and its panel/links by default
if command -v omarchy >/dev/null 2>&1 && omarchy pkg present superwhisper-bin; then
  echo "Removing Superwhisper dictation..."
  omarchy remove dictation superwhisper || true
fi

# Remove unused stock Omarchy web apps / launchers that come on fresh installs
for unused_app in \
  "Basecamp.desktop" "Discord.desktop" "Game Vibes.desktop" \
  "Google Contacts.desktop" "Google Maps.desktop" "Google Messages.desktop" "Google Photos.desktop" \
  "Herdr.desktop" "HEY.desktop" "Netflix.desktop" "Spotify.desktop" "WhatsApp.desktop" "Zoom.desktop"; do
  rm -f "$HOME/.local/share/applications/$unused_app"
done
if command -v update-desktop-database >/dev/null 2>&1 && [[ -d "$HOME/.local/share/applications" ]]; then
  update-desktop-database "$HOME/.local/share/applications" &>/dev/null || true
fi

if [[ -x "$REPO_DIR/scripts/setup-artcraft-mimes.sh" ]]; then
  echo "Checking ArtCraft desktop MIME entries..."
  "$REPO_DIR/scripts/setup-artcraft-mimes.sh"
fi

# Install local Folio plugins as real files (Folio rejects symlinked plugin scripts outside the plugin folder)
if [[ -d "$REPO_DIR/folio-plugins" ]]; then
  echo "Installing Folio plugins..."
  mkdir -p "$HOME/.local/share/folio/plugins"
  chmod 755 "$HOME/.local/share/folio" "$HOME/.local/share/folio/plugins"
  for plugin_src in "$REPO_DIR/folio-plugins"/*; do
    [[ -d "$plugin_src" ]] || continue
    plugin_dst="$HOME/.local/share/folio/plugins/$(basename "$plugin_src")"
    rm -rf "$plugin_dst"
    cp -a "$plugin_src" "$plugin_dst"
    find "$plugin_dst" -type d -exec chmod 755 {} +
    find "$plugin_dst" -type f ! -perm -u+x -exec chmod 644 {} +
    find "$plugin_dst" -type f -perm -u+x -exec chmod 755 {} +
  done
fi

if command -v systemctl >/dev/null 2>&1; then
  timers_to_enable=()
  for timer in paccache.timer fstrim.timer; do
    if systemctl list-unit-files "$timer" >/dev/null 2>&1 && ! systemctl is-enabled "$timer" >/dev/null 2>&1; then
      timers_to_enable+=("$timer")
    fi
  done
  if [[ "$(findmnt -no FSTYPE / 2>/dev/null)" == "btrfs" ]] && \
     systemctl list-unit-files btrfs-scrub@.timer >/dev/null 2>&1 && \
     ! systemctl is-enabled btrfs-scrub@-.timer >/dev/null 2>&1; then
    timers_to_enable+=(btrfs-scrub@-.timer)
  fi
  if (( ${#timers_to_enable[@]} > 0 )); then
    echo "Enabling maintenance timers: ${timers_to_enable[*]}"
    sudo systemctl enable --now "${timers_to_enable[@]}"
  fi

  if systemctl --user show-environment >/dev/null 2>&1; then
    echo "Enabling user maintenance timer and ArtCraft MIME watcher..."
    systemctl --user daemon-reload
    systemctl --user enable --now dotfiles-maintenance.timer artcraft-mimes.path
    systemctl --user mask omarchy-fcitx5.service omarchy-browser-prewarm.service >/dev/null 2>&1 || true
  fi
fi

# Desktop-only (AMD GPU, PCI vendor 0x1002): use GTK4 OpenGL renderer (ngl)
# for Hylki Flatpak and native GTK4 apps to avoid Vulkan stutter on AMD Vega,
# and keep AMD HDMI/DisplayPort audio sinks from suspending on idle
# (automatically skipped on Intel/NVIDIA laptops).
if grep -qix '0x1002' /sys/class/drm/card*/device/vendor 2>/dev/null; then
  echo "AMD GPU detected: configuring GTK4 OpenGL renderer and HDMI audio keep-alive..."
  mkdir -p "$HOME/.config/uwsm/env.d"
  printf 'export GSK_RENDERER=ngl\n' > "$HOME/.config/uwsm/env.d/90-amd-vega.conf"
  if command -v flatpak >/dev/null 2>&1 && flatpak info --user co.hyprlab.Hylki >/dev/null 2>&1; then
    flatpak override --user --env=GSK_RENDERER=ngl co.hyprlab.Hylki
  fi
  mkdir -p "$HOME/.config/wireplumber/wireplumber.conf.d"
  cat > "$HOME/.config/wireplumber/wireplumber.conf.d/51-amd-hdmi-no-suspend.conf" <<'EOF'
## Never suspend AMD HDMI/DisplayPort audio sinks after idle silence.
## Prevents DisplayPort audio link dropouts on AMD Vega + MSI monitors.

monitor.alsa.rules = [
  {
    matches = [
      {
        node.name = "~alsa_output\\.pci-.*\\.hdmi-.*"
      }
    ]
    actions = {
      update-props = {
        session.suspend-timeout-seconds = 0
      }
    }
  }
]
EOF
  systemctl --user restart wireplumber >/dev/null 2>&1 || true
fi

echo ""
echo "Optional next steps on a new machine:"
echo "  1. Reload Hyprland & shell:     hyprctl reload && omarchy restart shell"
echo "  2. Drop unwanted stock apps:    xargs -a packages/pkglist-drop.txt omarchy pkg drop"
echo "  3. Reinstall personal packages: xargs -a packages/pkglist-official.txt omarchy pkg add"
echo "  4. Reinstall AUR packages:      xargs -a packages/pkglist-aur.txt omarchy pkg aur add"
echo "  5. Reinstall Omarchy plugins:   while read -r url; do omarchy plugin add \"\$url\"; done < packages/omarchy-plugins.txt"
echo "  6. Reinstall Flatpak apps:      while read -r scope src ref; do [[ -n \"\$scope\" ]] && flatpak install -y \"--\$scope\" \"\$src\" \"\$ref\"; done < packages/flatpaks.txt"
