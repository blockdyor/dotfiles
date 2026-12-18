#!/usr/bin/env bash
set -euo pipefail

# Routine Arch/Omarchy maintenance:
# - Ensure weekly paccache.timer and fstrim.timer are enabled
# - Prune old pacman package archives and orphaned packages
# - Prune unused developer cache entries
# - Refresh ArtCraft desktop entry MimeType= declarations

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
USER_ONLY=0

case "${1:-}" in
  --user-only) USER_ONLY=1 ;;
  "") ;;
  *) echo "Usage: $0 [--user-only]" >&2; exit 2 ;;
esac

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
    echo "Pruning pacman package cache (keeping 3 versions)..."
    run_privileged paccache -rk3 || true
  fi

  mapfile -t orphans < <(pacman -Qdtq 2>/dev/null || true)
  if (( ${#orphans[@]} > 0 )); then
    echo "Orphan candidates: ${orphans[*]}"
    if [[ -t 0 ]] && read -r -p "Review removal with pacman? [y/N] " answer && [[ $answer == [yY] ]]; then
      run_privileged pacman -Rns "${orphans[@]}"
    fi
  else
    echo "No orphaned pacman packages found."
  fi
fi

echo "Pruning unused developer cache entries..."
if command -v uv >/dev/null 2>&1; then
  uv cache prune || true
fi

if command -v npm >/dev/null 2>&1; then
  npm cache verify || true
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
