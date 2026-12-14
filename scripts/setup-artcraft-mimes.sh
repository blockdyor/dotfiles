#!/usr/bin/env bash
set -euo pipefail

# Ensure ArtCraft AppImage desktop entries declare the MIME types needed for
# gio/xdg-mime registration and refresh the local desktop database.

APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
updated=0

ensure_mime_types() {
  local name="$1"
  local required_mimes="$2"
  local file="$APPS_DIR/$name"

  if [[ ! -f "$file" ]]; then
    echo "Skipping $name (not found in $APPS_DIR)"
    return 0
  fi

  local existing_line=""
  existing_line="$(grep -m1 '^MimeType=' "$file" || true)"

  if [[ -z "$existing_line" ]]; then
    local mime_val="${required_mimes%;};"
    local tmp
    tmp="$(mktemp)"
    awk -v line="MimeType=${mime_val}" '
      BEGIN { in_entry = 0; inserted = 0 }
      /^\[Desktop Entry\]/ { in_entry = 1; print; next }
      /^\[/ && in_entry && !inserted { print line; inserted = 1; in_entry = 0 }
      { print }
      END { if (!inserted) print line }
    ' "$file" > "$tmp"
    cat "$tmp" > "$file"
    rm -f "$tmp"
    echo "Added MimeType= to $name"
    updated=1
    return 0
  fi

  local current_val="${existing_line#MimeType=}"
  local normalized=";${current_val%;};"
  local new_val="${current_val%;}"
  local added=0

  local IFS=';'
  local mime
  for mime in $required_mimes; do
    [[ -z "$mime" ]] && continue
    if [[ "$normalized" != *";${mime};"* ]]; then
      if [[ -n "$new_val" ]]; then
        new_val="${new_val};${mime}"
      else
        new_val="${mime}"
      fi
      normalized="${normalized}${mime};"
      added=1
    fi
  done

  if (( added == 0 )); then
    echo "Up to date: $name"
    return 0
  fi

  local tmp
  tmp="$(mktemp)"
  awk -v newline="MimeType=${new_val};" '
    !done && /^MimeType=/ { print newline; done = 1; next }
    { print }
  ' "$file" > "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
  echo "Updated MimeType= in $name"
  updated=1
}

if [[ ! -d "$APPS_DIR" ]]; then
  echo "Applications directory not found: $APPS_DIR"
  exit 0
fi

ensure_mime_types "ai.storyteller.pdfcraft.desktop" \
  "application/pdf"

ensure_mime_types "ai.storyteller.photocraft.desktop" \
  "image/png;image/jpeg;image/webp;image/gif;image/bmp;image/tiff;image/svg+xml;image/avif;image/heic;image/heif;image/jxl;image/vnd.adobe.photoshop"

ensure_mime_types "ai.storyteller.lightcraft.desktop" \
  "image/x-canon-cr2;image/x-nikon-nef;image/x-sony-arw;image/x-adobe-dng"

ensure_mime_types "ai.storyteller.wordcraft.desktop" \
  "application/vnd.openxmlformats-officedocument.wordprocessingml.document;application/msword;application/vnd.oasis.opendocument.text;application/rtf"

ensure_mime_types "ai.storyteller.gridcraft.desktop" \
  "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet;application/vnd.ms-excel;application/vnd.oasis.opendocument.spreadsheet;text/csv"

ensure_mime_types "ai.storyteller.deckcraft.desktop" \
  "application/vnd.openxmlformats-officedocument.presentationml.presentation;application/vnd.ms-powerpoint;application/vnd.oasis.opendocument.presentation"

ensure_mime_types "ai.storyteller.filmcraft.desktop" \
  "video/mp4;video/x-matroska;video/quicktime;video/webm;video/x-msvideo"

if command -v update-desktop-database >/dev/null 2>&1; then
  if (( updated == 1 )) || [[ ! -f "$APPS_DIR/mimeinfo.cache" ]]; then
    echo "Updating desktop database in $APPS_DIR..."
    update-desktop-database "$APPS_DIR"
  fi
fi
