#!/usr/bin/env bash
# Run before restore.sh --setup so per-app settings have an installed target.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
case "${1:-}" in
  desktop|thinkpad) profile=$1 ;;
  *) echo "Usage: $0 desktop|thinkpad" >&2; exit 2 ;;
esac
xargs -r -a packages/pkglist-official.txt omarchy pkg add
if [[ $profile == thinkpad ]]; then omarchy pkg add hypridle tailscale; fi
xargs -r -a packages/pkglist-aur.txt omarchy pkg aur add
while read -r url; do
  if [[ -n "$url" ]]; then omarchy plugin add "$url"; fi
done < packages/omarchy-plugins.txt
while read -r scope src ref; do
  [[ -n "$scope" ]] || continue
  if [[ "$src" == flathub ]]; then
    flatpak remote-add --if-not-exists "--$scope" flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  fi
  flatpak install -y "--$scope" "$src" "$ref"
done < packages/flatpaks.txt
