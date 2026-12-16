#!/usr/bin/env bash
set -euo pipefail

# Routine Arch/Omarchy maintenance:
# - Ensure weekly paccache.timer and fstrim.timer are enabled
# - Prune old pacman package archives and orphaned packages
# - Clear safe AUR and developer tool caches
# - Refresh ArtCraft desktop entry MimeType= declarations

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
USER_ONLY=0

if [[ "${1:-}" == "--user-only" ]]; then
  USER_ONLY=1
fi

run_privileged() {
  if (( EUID == 0 )); then
    "$@"
  else
    sudo "$@"
  fi
}

if (( USER_ONLY == 0 )); then
  echo "Checking maintenance timers..."
  timers_to_enable=()
  for timer in paccache.timer fstrim.timer; do
    if systemctl list-unit-files "$timer" >/dev/null 2>&1; then
      if ! systemctl is-enabled "$timer" >/dev/null 2>&1; then
        timers_to_enable+=("$timer")
      fi
    fi
  done

  if (( ${#timers_to_enable[@]} > 0 )); then
    echo "Enabling timers: ${timers_to_enable[*]}"
    run_privileged systemctl enable --now "${timers_to_enable[@]}"
  else
    echo "Timers already enabled (paccache.timer, fstrim.timer)."
  fi

  if command -v paccache >/dev/null 2>&1; then
    echo "Pruning pacman package cache (keeping 1 version)..."
    run_privileged paccache -rk1 || true
    run_privileged paccache -ruk0 || true
  fi

  mapfile -t orphans < <(pacman -Qdtq 2>/dev/null || true)
  if (( ${#orphans[@]} > 0 )); then
    echo "Removing orphaned packages: ${orphans[*]}"
    run_privileged pacman -Rns --noconfirm "${orphans[@]}"
  else
    echo "No orphaned pacman packages found."
  fi
fi

echo "Cleaning user AUR and dev caches..."
for dir in "$CACHE_DIR/yay" "$CACHE_DIR/electron" "$CACHE_DIR/node-gyp" "$CACHE_DIR/pnpm"; do
  if [[ -d "$dir" ]]; then
    find "$dir" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +
  fi
done

if command -v mise >/dev/null 2>&1; then
  mise cache clear || true
fi

if command -v uv >/dev/null 2>&1; then
  uv cache prune || true
fi

if command -v npm >/dev/null 2>&1; then
  npm cache clean --force >/dev/null 2>&1 || true
elif [[ -d "$HOME/.npm/_cacache" ]]; then
  rm -rf "$HOME/.npm/_cacache"
fi

if command -v flatpak >/dev/null 2>&1; then
  flatpak uninstall --user --unused -y >/dev/null 2>&1 || true
fi

if [[ -x "$REPO_DIR/scripts/setup-artcraft-mimes.sh" ]]; then
  echo "Refreshing ArtCraft desktop MIME entries..."
  "$REPO_DIR/scripts/setup-artcraft-mimes.sh"
fi

echo "Maintenance complete."
df -h "$HOME"
