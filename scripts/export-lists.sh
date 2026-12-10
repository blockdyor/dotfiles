#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="$REPO_DIR/packages"
mkdir -p "$PKG_DIR"

pacman -Qqen | sort > "$PKG_DIR/pkglist-official.txt"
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

echo "Updated:"
wc -l "$PKG_DIR/pkglist-official.txt" "$PKG_DIR/pkglist-aur.txt" "$PKG_DIR/omarchy-plugins.txt"
