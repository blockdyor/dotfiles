#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
usage() {
  echo "Usage: $0 --profile desktop|thinkpad [--dry-run] [--backup] [--setup]"
  echo "By default only link files. --setup also applies Omarchy and system settings."
}

profile=
setup=0
dry_run=0
options=()
while (( $# )); do
  case $1 in
    --profile) profile=${2:?Missing profile}; shift ;;
    --dry-run) dry_run=1; options+=("$1") ;;
    --backup) options+=("$1") ;;
    --setup) setup=1 ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
  shift
done
cd "$REPO_DIR"
python3 scripts/link.py --profile "$profile" "${options[@]}"
if (( setup == 0 )); then exit 0; fi
unused_apps=(
  "Basecamp.desktop" "Discord.desktop" "Game Vibes.desktop"
  "Google Contacts.desktop" "Google Maps.desktop" "Google Messages.desktop" "Google Photos.desktop"
  "Herdr.desktop" "HEY.desktop" "Netflix.desktop" "Spotify.desktop" "WhatsApp.desktop" "Zoom.desktop"
)
if (( dry_run )); then
  echo "Setup: black wallpaper, remove Superwhisper and back up matching launchers:"
  printf '  %s\n' "${unused_apps[@]}"
  echo "Copy Folio plugins to ~/.local/share/folio/plugins and refresh MIME and icon caches."
  echo "Enable available paccache.timer, fstrim.timer and Btrfs root scrub timer."
  echo "Enable dotfiles-maintenance.timer and artcraft-mimes.path."
  echo "Mask omarchy-fcitx5.service and omarchy-browser-prewarm.service."
  if [[ $profile == thinkpad ]]; then
    echo "Use rounded corners and restart hyprsunset if running."
  else
    echo "On AMD: set GTK and Hylki renderer, configure HDMI audio and restart WirePlumber."
  fi
  exit 0
fi
if [[ $profile == thinkpad ]]; then
  omarchy hyprland corners rounded
  if pgrep -x hyprsunset >/dev/null; then "$REPO_DIR/tools/.local/bin/dotfiles-restart-hyprsunset"; fi
fi

if command -v gtk-update-icon-cache >/dev/null 2>&1 && [[ -d "$HOME/.local/share/icons/hicolor" ]]; then
  echo "Refreshing icon cache..."
  gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor"
fi

if command -v omarchy >/dev/null 2>&1 && [[ -f "$HOME/.config/omarchy/backgrounds/black.png" ]]; then
  echo "Applying blank black wallpaper..."
  omarchy theme bg set "$HOME/.config/omarchy/backgrounds/black.png"
fi

setup_backup=
backup_item() {
  if [[ -z "$setup_backup" ]]; then
    local dir="$HOME/.local/state/dotfiles/backups"
    mkdir -p "$dir"
    setup_backup=$(mktemp -d "$dir/setup-$(date +%Y%m%d-%H%M%S)-XXXXXX")
    echo "Setup backup: $setup_backup"
  fi
  local target="$setup_backup/${1#"$HOME"/}"
  mkdir -p "$(dirname "$target")"
  mv -- "$1" "$target"
}

# Remove stock Superwhisper dictation and its panel/links by default
if command -v omarchy >/dev/null 2>&1 && omarchy pkg present superwhisper-bin; then
  echo "Removing Superwhisper dictation..."
  omarchy remove dictation superwhisper
fi

# Remove unused stock Omarchy web apps / launchers that come on fresh installs
for unused_app in "${unused_apps[@]}"; do
  launcher="$HOME/.local/share/applications/$unused_app"
  if [[ -f "$launcher" || -L "$launcher" ]]; then
    backup_item "$launcher"
  fi
done
if command -v update-desktop-database >/dev/null 2>&1 && [[ -d "$HOME/.local/share/applications" ]]; then
  update-desktop-database "$HOME/.local/share/applications"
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
    if [[ -e "$plugin_dst" || -L "$plugin_dst" ]]; then
      if [[ ! -L "$plugin_dst" ]] && diff -qr "$plugin_src" "$plugin_dst" >/dev/null; then continue; fi
      backup_item "$plugin_dst"
    fi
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
    systemctl --user mask omarchy-fcitx5.service omarchy-browser-prewarm.service
  fi
fi

# Desktop-only (AMD GPU, PCI vendor 0x1002): use GTK4 OpenGL renderer (ngl)
# for Hylki Flatpak and native GTK4 apps to avoid Vulkan stutter on AMD Vega,
# and keep AMD HDMI/DisplayPort audio sinks from suspending on idle
# (automatically skipped on Intel/NVIDIA laptops).
if [[ $profile == desktop ]] && grep -qix '0x1002' /sys/class/drm/card*/device/vendor 2>/dev/null; then
  echo "AMD GPU detected: configuring GTK4 OpenGL renderer and HDMI audio keep-alive..."
  for config in "$HOME/.config/uwsm/env.d/90-amd-vega.conf" \
                "$HOME/.config/wireplumber/wireplumber.conf.d/51-amd-hdmi-no-suspend.conf"; do
    template="$REPO_DIR/scripts/amd/${config##*/}"
    if [[ -f "$config" && ! -L "$config" ]] && cmp -s "$template" "$config"; then continue; fi
    if [[ -f "$config" || -L "$config" ]]; then backup_item "$config"; fi
    install -Dm644 -T "$template" "$config"
  done
  if command -v flatpak >/dev/null 2>&1 && flatpak info --user co.hyprlab.Hylki >/dev/null 2>&1; then
    flatpak override --user --env=GSK_RENDERER=ngl co.hyprlab.Hylki
  fi
  systemctl --user restart wireplumber
fi

echo "Setup complete. Reload Hyprland and restart the Omarchy shell."
