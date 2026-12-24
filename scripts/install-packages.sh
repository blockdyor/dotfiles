#!/usr/bin/env bash
# Run before restore.sh --setup so per-app settings have an installed target.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
case "${1:-}" in
  desktop|thinkpad) profile=$1 ;;
  *) echo "Usage: $0 desktop|thinkpad" >&2; exit 2 ;;
esac
xargs -r -a packages/pkglist-official.txt omarchy pkg add
if [[ $profile == thinkpad ]]; then
  xargs -r -a packages/pkglist-thinkpad.txt omarchy pkg add
fi
xargs -r -a packages/pkglist-aur.txt omarchy pkg aur add
# Leave stdin connected to the terminal for Omarchy's trust prompt.
while IFS= read -r url <&3; do
  [[ -n "$url" ]] || continue
  for plugin in "$HOME/.config/omarchy/plugins"/*/; do
    [[ -e "$plugin/.git" && -f "$plugin/manifest.json" ]] || continue
    origin=$(git -C "$plugin" remote get-url origin 2>/dev/null) || continue
    if [[ ${origin%.git} == "${url%.git}" ]]; then
      echo "Already installed: $url"
      continue 2
    fi
  done
  omarchy plugin add "$url"
done 3< packages/omarchy-plugins.txt
while read -r scope src ref; do
  [[ -n "$scope" ]] || continue
  if [[ "$src" == flathub ]]; then
    flatpak remote-add --if-not-exists "--$scope" flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  fi
  flatpak install -y "--$scope" "$src" "$ref"
done < packages/flatpaks.txt
