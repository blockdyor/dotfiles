# Omarchy Dotfiles

Personal Omarchy Linux configuration managed with [GNU Stow](https://www.gnu.org/software/stow/).

## Packages Included

| Package | Contents |
|---------|----------|
| `hypr` | Hyprland config (`~/.config/hypr/`) — bindings, input, look & feel, monitors, autostart, idle |
| `omarchy` | Omarchy shell (`shell.json`), branding, defaults, menu extensions, hooks, templates |
| `shell` | `~/.bashrc`, `~/.bash_profile`, `~/.zshrc`, `~/.zprofile`, `~/.XCompose`, `starship.toml` |
| `git` | `~/.config/git/config` |
| `terminals` | `alacritty`, `foot`, `ghostty`, `kitty`, `tmux` |
| `tools` | `btop` (`btop.conf`), `lazygit` |
| `nvim` | Neovim config (excluding Omarchy's dynamic `theme.lua` symlink) |
| `webapps` | `~/.config/mimeapps.list` and custom web app `.desktop` launchers |
| `packages/` | Exported official Arch/Omarchy packages, AUR packages, and Omarchy plugin Git URLs |

`.stowrc` sets `--target=~` and `--no-folding`, so Stow always symlinks individual files and never folds directories like `~/.config/omarchy/` or `~/.local/share/applications/` into this repo.

## Day-to-Day Usage

Because your live configs are symlinked into `~/dotfiles`, edits you make normally are tracked automatically:

```bash
cd ~/dotfiles
./scripts/export-lists.sh   # Refresh package & plugin lists
git status
git diff
git add -A
git commit -m "Update configs"
git push
```

> **Note:** If an Omarchy command or GUI rewrites a file atomically (replacing its symlink with a regular file, e.g. `shell.json`), pull the updated file back into the repo with:
> ```bash
> cd ~/dotfiles && stow --adopt omarchy
> ```

## Restore on a New Omarchy Machine

```bash
omarchy pkg add stow
git clone https://github.com/blockdyor/dotfiles.git ~/dotfiles
cd ~/dotfiles

# Stow desired packages (back up any conflicting default files first, or use --adopt then git checkout)
stow hypr omarchy shell git terminals tools nvim webapps
```

> **Tip:** If the new computer has different monitors, edit `~/.config/hypr/monitors.lua` after restoring (or skip stowing `monitors.lua`).

To also reinstall packages and Omarchy shell plugins:

```bash
cd ~/dotfiles
xargs -a packages/pkglist-official.txt omarchy pkg add
xargs -a packages/pkglist-aur.txt omarchy pkg aur add
while read -r url; do omarchy plugin add "$url"; done < packages/omarchy-plugins.txt
```
