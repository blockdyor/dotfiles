# Omarchy dotfiles

[![SonarCloud Quality Gate](https://sonarcloud.io/api/project_badges/measure?project=blockdyor_dotfiles&metric=alert_status)](https://sonarcloud.io/dashboard?id=blockdyor_dotfiles)

Both computers use `main`. GNU Stow links individual files into the home directory. The profile selects the Hyprland input, display, autostart, idle and Omarchy shell settings.

| Profile | Display and input | Idle behaviour |
| --- | --- | --- |
| `desktop` | External monitor at scale 1, opaque bar and MV7+ controls | Desktop lock and screensaver timers are set to 999999 seconds |
| `thinkpad` | eDP-1 at scale 1.25, natural scrolling and accelerated trackpad | Screensaver after 5 minutes, lock after 10, suspend after 30 |

See the [desktop guide](docs/desktop-z370p-d3-i3-8300-rx-vega.md) and [ThinkPad guide](docs/thinkpad-t14-setup.md) for machine setup.

## Fresh install

Clone into `~/dotfiles`. The user services reference this path. Choose one profile and preview the links.

```bash
omarchy pkg add stow python
git clone https://github.com/blockdyor/dotfiles.git ~/dotfiles
cd ~/dotfiles
profile=desktop  # or thinkpad
./scripts/restore.sh --profile "$profile" --dry-run
./scripts/restore.sh --profile "$profile" --backup
```

By default the script only links files. It stops before replacing conflicting paths unless you pass `--backup`. Backups keep their home-relative paths in a timestamped directory under `~/.local/state/dotfiles/backups/`. A failed Stow operation restores the displaced files. To recover a file manually, unlink its new symlink first and move the saved entry back to its original location. Relative symlinks in a backup resolve correctly once returned there.

Configure the Git email for signed commits on a fresh machine. Use an address verified by GitHub and available on your key.

```bash
git config --file ~/.config/git/identity.local user.email 'YOUR_VERIFIED_EMAIL'
gh auth login
```

## Upgrade from the old layout

Start with a clean working tree. Save any local edits first, including untracked launchers. On the ThinkPad set `profile=thinkpad` before the switch.

```bash
cd ~/dotfiles
git status --short
profile=desktop  # or thinkpad
previous=$(git rev-parse HEAD)
git fetch origin
git switch main
git merge --ff-only origin/main
python3 scripts/migrate-local.py "$profile" "$previous"
./scripts/restore.sh --profile "$profile" --dry-run
./scripts/restore.sh --profile "$profile" --backup
hyprctl reload && hyprctl configerrors
```

The one-time migration reads a trusted pre-profile revision. It recovers your Git email, LAN launchers, CasaOS service name, desktop filesystem UUIDs and personalized clock into the ignored `local/` directory. It keeps existing private files. Back up this directory separately. The migration does not rewrite Git history.

## Optional packages and system settings

Read the lists in `packages/` before installing. The installer adds official packages, AUR packages, shell plugins and Flatpaks. It adds hypridle and tailscale on the ThinkPad. Install DeckCraft through ArtCraft. Check other foreign packages for AUR availability before restoring.

```bash
./scripts/install-packages.sh "$profile"
./scripts/restore.sh --profile "$profile" --setup --dry-run
./scripts/restore.sh --profile "$profile" --setup
```

Run setup after installing Hylki so the AMD renderer override can apply. Setup also applies the wallpaper, removes Superwhisper and selected stock launchers, refreshes MIME entries, copies Folio plugins, enables maintenance timers and masks the fcitx5 and browser prewarm user services. It sets rounded corners on the ThinkPad. On the AMD desktop it configures GTK and HDMI audio. These system and app changes are separate from the Stow backup. The drive helper is a separate manual step in the desktop guide.

To remove additional stock packages, review `packages/pkglist-drop.txt` first. The removal runs without confirmation.

```bash
xargs -r -a packages/pkglist-drop.txt omarchy pkg drop
```

## Layout and local settings

| Directory | Contents |
| --- | --- |
| `profiles/{desktop,thinkpad}` | Machine-specific Hyprland files and shell layout |
| `hypr`, `omarchy` | Shared bindings, appearance, hooks, menu, branding and templates |
| `shell`, `git`, `terminals` | Bash, Zsh, Starship, Git, terminal emulators and tmux |
| `tools`, `nvim`, `webapps` | User services, app settings, Neovim, MIME associations, launchers and icons |
| `folio-plugins` | Folder icons and SMB discovery, copied as real files for Folio |
| `local/common`, `local/<profile>` | Ignored Stow packages using paths relative to home |

Private files should have unique paths. One override is supported. A private `local/<profile>/.config/omarchy/shell.json` replaces that profile's entire public layout, so review future bar changes manually. Keep private keys, tokens and credentials outside this repository. The public Git config contains a signing key ID. Git also records the author email in commit metadata.

## Everyday use

Edit a linked file in place, then review the diff. If a GUI replaces a link, compare the regular file with its repository copy before restoring the link with `--backup`. Copy the changes you want into the correct package first. New web launchers and icons go under `webapps/.local/share/` or the private equivalent. Quote URLs in desktop Exec lines.

```bash
cd ~/dotfiles
./scripts/export-lists.sh
git status --short
git diff
# Stage the intended paths, then check the staged changes.
git diff --cached
```

Export requires pacman and Flatpak. It stages all four lists before replacing files and refuses to empty an existing list. Review plugin URLs and foreign packages before committing.

On the other machine, with a clean working tree, run the following using its profile.

```bash
git pull --ff-only
./scripts/restore.sh --profile "$profile"
hyprctl reload && hyprctl configerrors
```

The weekly user timer prunes unused uv and Flatpak data, verifies npm's cache and refreshes ArtCraft MIME entries. The path watcher also refreshes entries after upgrades. Manual `./scripts/maintenance.sh` keeps three cached package versions and asks before reviewing orphan removal.

## Checks

Run `python3 tests/check.py` with Stow, ShellCheck, Lua, desktop-file-utils and Git installed. The checks use a temporary home for link and export tests, scan tracked files for common credential patterns and validate scripts, JSON and desktop entries. GitHub Actions runs them on pushes and pull requests.
