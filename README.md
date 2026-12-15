# Omarchy Dotfiles

Personal [Omarchy](https://omarchy.org/) Linux configuration managed with [GNU Stow](https://www.gnu.org/software/stow/).

## How It Works

Every folder like `hypr/`, `omarchy/`, or `shell/` mirrors the layout of your home directory (`~`). GNU Stow creates symlinks from `~` and `~/.config/` pointing into `~/dotfiles/`, so:

- Editing `~/.config/hypr/bindings.lua` actually edits `~/dotfiles/hypr/.config/hypr/bindings.lua`.
- Git automatically sees your changes and tracks their full history.
- `.stowrc` sets `--target=~` and `--no-folding`, so Stow always symlinks **individual files** and never turns whole directories like `~/.config/omarchy/` or `~/.local/share/applications/` into symlinks (keeping Omarchy's generated theme files, caches, and plugin repos out of Git).

---

## What's Included

| Package / Folder | Contents |
|------------------|----------|
| `hypr` | Hyprland config (`~/.config/hypr/`) — keybindings, input, look & feel, monitors, autostart, idle, hyprsunset |
| `omarchy` | Omarchy shell (`shell.json`), branding, defaults, menu extensions, hooks, templates |
| `shell` | `~/.bashrc`, `~/.bash_profile`, `~/.zshrc`, `~/.zprofile`, `~/.XCompose`, `~/.config/starship.toml` |
| `git` | `~/.config/git/config` |
| `terminals` | `alacritty`, `foot`, `ghostty`, `kitty`, `tmux` |
| `tools` | `btop` (`btop.conf`), `lazygit`, and systemd user maintenance units (`dotfiles-maintenance.timer`, `artcraft-mimes.path`) |
| `nvim` | Neovim config (Omarchy's dynamic `lua/plugins/theme.lua` symlink is intentionally left unmanaged) |
| `webapps` | `~/.config/mimeapps.list`, custom web app `.desktop` launchers in `~/.local/share/applications/`, and custom web app icons in `~/.local/share/icons/hicolor/256x256/apps/` |
| `packages/` | Exported lists of official Arch/Omarchy packages, AUR packages, Omarchy plugin Git URLs, and Flatpak apps |
| `scripts/` | Helper scripts (`export-lists.sh`, `restore.sh`, `setup-artcraft-mimes.sh`, and `maintenance.sh`) |

---

## Day-to-Day Backup

Whenever you change settings or install new packages, web apps, or Omarchy plugins:

```bash
cd ~/dotfiles

# 1. Refresh your installed Arch/AUR package lists and Omarchy plugin URLs
./scripts/export-lists.sh

# 2. Review what changed (double-check no secrets slipped in!)
git status
git diff

# 3. Commit and push to GitHub
git add -A
git commit -m "Update dotfiles"
git push
```

### If an Omarchy tool or GUI overwrites a symlink
Some tools update a file by replacing it with a fresh copy (turning the symlink back into a regular file — for example, `~/.config/omarchy/shell.json` after changing bar settings). If your edits don't show up in `git status`, re-adopt the file into `~/dotfiles`:

```bash
cd ~/dotfiles
stow --adopt omarchy
git diff
git add -A && git commit -m "Update shell.json" && git push
```

### Adding a new config file or web app
1. Move the file(s) into the matching package under `~/dotfiles/`, keeping paths relative to `~`:
   ```bash
   # Example: tracking a new web app launcher and its custom icon
   mv ~/.local/share/applications/MyApp.desktop ~/dotfiles/webapps/.local/share/applications/
   mv ~/.local/share/icons/hicolor/256x256/apps/myapp.png ~/dotfiles/webapps/.local/share/icons/hicolor/256x256/apps/
   ```
   *(Skip the second `mv` if the web app uses a built-in Omarchy icon instead of a custom `.png`.)*
2. Re-stow that package to recreate the symlinks and refresh the icon cache:
   ```bash
   cd ~/dotfiles
   stow webapps
   gtk-update-icon-cache -f -t ~/.local/share/icons/hicolor
   ```
3. Commit and push:
   ```bash
   git add -A && git commit -m "Add MyApp web app" && git push
   ```

---

## Syncing Across Multiple Computers

To pull the latest changes onto another computer that already uses this repo:

```bash
cd ~/dotfiles
git pull

# Restow all packages (picks up any newly added files and web app icons)
stow -R hypr omarchy shell git terminals tools nvim webapps
gtk-update-icon-cache -f -t ~/.local/share/icons/hicolor

# Reload Hyprland and the Omarchy shell
hyprctl reload
omarchy restart shell
```

---

## Restoring on a Fresh Omarchy Machine

### 1. Install GNU Stow and clone this repo
```bash
omarchy pkg add stow
git clone https://github.com/blockdyor/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

### 2. Stow your config packages
Run the helper script (or `stow` directly):
```bash
./scripts/restore.sh
```

> **Handling conflicts on a fresh install:** A brand-new Omarchy install already comes with default files at `~/.config/hypr/`, `~/.config/omarchy/shell.json`, `~/.bashrc`, etc. If `stow` refuses to overwrite existing files, you can replace them with your GitHub versions in two commands:
> ```bash
> cd ~/dotfiles
> stow --adopt hypr omarchy shell git terminals tools nvim webapps
> git checkout -- .
> gtk-update-icon-cache -f -t ~/.local/share/icons/hicolor
> ```
> *(`--adopt` moves the stock defaults into `~/dotfiles` and creates the symlinks; `git checkout -- .` immediately restores your saved versions from Git; `gtk-update-icon-cache` refreshes restored web app icons.)*

> **Different monitors?** If the new computer has different displays, edit `~/.config/hypr/monitors.lua` after restoring so it matches that machine's hardware.

### 3. Apply Hyprland and shell settings
```bash
hyprctl reload
omarchy restart shell
```

### 4. Reinstall packages and Omarchy shell plugins (optional)
```bash
cd ~/dotfiles

# Official Arch & Omarchy repo packages
xargs -a packages/pkglist-official.txt omarchy pkg add

# AUR packages
xargs -a packages/pkglist-aur.txt omarchy pkg aur add

# Omarchy shell plugins
while read -r url; do
  [[ -n "$url" ]] && omarchy plugin add "$url"
done < packages/omarchy-plugins.txt

# Flatpak apps (e.g. Hylki)
flatpak remote-add --if-not-exists --user flathub https://dl.flathub.org/repo/flathub.flatpakrepo
while read -r scope src ref; do
  [[ -n "$scope" ]] && flatpak install -y "--$scope" "$src" "$ref"
done < packages/flatpaks.txt
```

*(To copy AI coding-agent logins from an old Omarchy machine to a new one without putting tokens in Git, use `omarchy agent account copy <ssh-host>`.)*

---

## System Maintenance

Automatic maintenance enabled by `./scripts/restore.sh`:
- **System timers (weekly):** `paccache.timer` (prunes `/var/cache/pacman/pkg`) and `fstrim.timer` (SSD TRIM).
- **User timer (weekly):** `dotfiles-maintenance.timer` runs `scripts/maintenance.sh --user-only` at low priority to clean AUR/dev caches (`yay`, `mise`, `uv`, `npm`, `electron`, `node-gyp`, `pnpm`) and refresh ArtCraft MIME entries.
- **Path watcher (immediate):** `artcraft-mimes.path` watches `~/.local/share/applications/ai.storyteller.*.desktop` and automatically re-runs `scripts/setup-artcraft-mimes.sh` whenever ArtCraft Launcher updates an AppImage.

Run the full cleanup script manually anytime (including `sudo` pacman cache pruning and orphan removal):

```bash
cd ~/dotfiles
./scripts/maintenance.sh
```

---

## Unstowing (Removing Symlinks)

To remove the symlinks created by any package without deleting the files inside `~/dotfiles`:

```bash
cd ~/dotfiles
stow -D <package>   # e.g. stow -D terminals
```

---

## Security & Privacy

Because this repository is **public**, never commit sensitive data:
- No SSH private keys (`~/.ssh/`) or GPG private keys (`~/.gnupg/`)
- No API keys, OAuth tokens, passwords, or browser profiles
- Always check `git diff` before pushing

To make the repository private at any time:
```bash
gh repo edit blockdyor/dotfiles --visibility private
```
