# Omarchy dotfiles

[![SonarCloud Quality Gate](https://sonarcloud.io/api/project_badges/measure?project=blockdyor_dotfiles&metric=alert_status)](https://sonarcloud.io/dashboard?id=blockdyor_dotfiles)

Both machines use `main`. GNU Stow links individual files into your home directory. Keep the checkout at `~/dotfiles` because the user services run scripts there.

| Profile and setup guide | Desktop settings | Idle behaviour |
| --- | --- | --- |
| [desktop](docs/desktop-z370p-d3-i3-8300-rx-vega.md) | Scale 1, VRR off, opaque bar, MV7+ controls | Screensaver and lock after 999999 seconds, about 11.6 days |
| [thinkpad](docs/thinkpad-t14-setup.md) | Scale 1.25, natural scrolling, glassy bar, Tailscale widget | Screensaver after 5 minutes, lock after 10, suspend after 30 with Hypridle running |

Already using profiles? [Sync changes](#sync-changes). For a checkout that predates profiles, [save the old revision](#legacy-migration) before pulling.

## Fresh install

On Omarchy, choose this machine's profile and preview the links.

```bash
omarchy pkg add stow python
git clone https://github.com/blockdyor/dotfiles.git ~/dotfiles
cd ~/dotfiles
profile=desktop  # or thinkpad
./scripts/restore.sh --profile "$profile" --dry-run
```

Review the output, then run `./scripts/restore.sh --profile "$profile" --backup` in the same terminal. Restore stops on conflicts unless you request backups. Packages and system changes are [separate steps](#optional-setup).

Log out and back in after first setup so startup applications run. Check `hyprctl configerrors` and `jq '.idle' ~/.config/omarchy/shell.json`. On the ThinkPad, expect `screensaver=300` and `lock=600`. Check [private settings](#private-settings) if they differ.

## Sync changes

Edit linked files in place. If an app replaces a symlink, compare the live file with its repository copy and save the edits you want before relinking. Review `git status --short`, `git diff` and `git diff --cached` before committing.

On the other machine, start from a clean checkout and choose its own profile.

```bash
cd ~/dotfiles
profile=desktop  # or thinkpad
git pull --ff-only &&
  ./scripts/restore.sh --profile "$profile" --dry-run
```

Review changed paths and idle warnings. Run `./scripts/restore.sh --profile "$profile"`, adding `--backup` to accept replacements and retire old links. Then run `hyprctl reload && hyprctl configerrors`.

**Recovery.** Restore records managed paths in `~/.local/state/dotfiles/links.json`. Removed files are retired only if their links still point directly at this checkout. Backup directories under `~/.local/state/dotfiles/backups/` preserve home-relative paths. Failed Stow operations roll back displaced files. To recover a file manually, verify and unlink the new symlink, then move the saved entry back to its original path.

## Optional setup

Review [the package lists](packages/) first, especially foreign packages and plugin sources. Run in a terminal to answer Omarchy's trust prompt. The installer adds official packages, AUR packages, plugins and Flatpaks. Only the ThinkPad adds Hypridle and Tailscale. Install DeckCraft through ArtCraft.

```bash
cd ~/dotfiles
profile=desktop  # or thinkpad
./scripts/install-packages.sh "$profile" &&
  ./scripts/restore.sh --profile "$profile" --setup --dry-run
```

After reviewing the preview, run `./scripts/restore.sh --profile "$profile" --setup`. Setup applies the wallpaper, removes Superwhisper and selected launchers, copies Folio plugins, refreshes MIME entries, enables maintenance timers and masks two user services. It sets rounded corners on the ThinkPad and configures GTK, Hylki and HDMI audio on AMD desktops.

**Link backups cannot undo all setup changes.** [Drive configuration and Downloads redirection](docs/desktop-z370p-d3-i3-8300-rx-vega.md#desktop-drives) require separate commands. Additional package removal runs without confirmation. Review [the removal list](packages/pkglist-drop.txt) before running `xargs -r -a packages/pkglist-drop.txt omarchy pkg drop`.

## Private settings

The shared Git config signs commits and tags. Use a verified address on your signing key. See [YubiKey setup](docs/thinkpad-t14-setup.md#git-signing) for either machine.

```bash
git config --file ~/.config/git/identity.local user.email 'YOUR_VERIFIED_EMAIL'
gh auth login
```

Back up the ignored `local/` directory separately. Keep keys, tokens and credentials outside the checkout. Use unique home-relative paths and rerun restore after adding files.

| Path under `local/` | Purpose |
| --- | --- |
| `common/.config/git/identity.local` | Git email if managed through Stow |
| `common/.local/share/applications/` | LAN launchers |
| `common/.config/dotfiles/casaos-service` | Optional mDNS name for Folio |
| `desktop/.config/dotfiles/{wd-blue,icy-box}-uuid` | One filesystem UUID per file |
| `<profile>/.config/omarchy/shell.json` | **Replaces the entire profile layout, including idle timers** |

Check `readlink -f ~/.config/omarchy/shell.json` after upgrades. For a stale override, back it up, start from the current profile's JSON and transfer the personal clock fields and any other deliberate edits into the private copy.

## Legacy migration

<details>
<summary>Upgrade a trusted checkout from before profiles existed</summary>

Save local edits and untracked launchers first. Check `git status --short` and stop if the tree is dirty.

```bash
cd ~/dotfiles
profile=desktop  # or thinkpad
previous=$(git rev-parse HEAD) &&
  git fetch origin &&
  git switch main &&
  git merge --ff-only origin/main &&
  python3 scripts/migrate-local.py "$profile" "$previous" &&
  ./scripts/restore.sh --profile "$profile" --dry-run
```

Migration recovers the email, LAN launchers, CasaOS service name and desktop UUIDs. A personalized clock contributes only its birth year to a copy of the selected profile. Existing private files are preserved. Inspect `local/` and the preview before running `./scripts/restore.sh --profile "$profile" --backup`. Git history remains unchanged.

</details>

## Maintenance and checks

- Use `./scripts/export-lists.sh` with pacman and Flatpak to refresh four shared lists. Review all changes for machine-specific differences. Edit [ThinkPad packages](packages/pkglist-thinkpad.txt) separately.
- Weekly maintenance prunes unused uv and Flatpak data, verifies npm's cache and refreshes ArtCraft MIME entries. The path watcher also refreshes entries after upgrades. Manual `./scripts/maintenance.sh` keeps three cached package versions and asks before reviewing orphans.
- Run `python3 tests/check.py` with Git, Stow, ShellCheck, Lua and desktop-file-utils installed. GitHub Actions runs the same offline checks on pushes and pull requests.
