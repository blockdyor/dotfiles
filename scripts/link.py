"""Plan file conflicts first, then let GNU Stow create the links."""
import argparse
from datetime import datetime
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HOME = Path.home()
SHARED = "hypr omarchy shell git terminals tools nvim webapps".split()
SHELL = Path(".config/omarchy/shell.json")


def plan(profile):
    groups = [(ROOT, SHARED, False)]
    private = ROOT / "local"
    custom_shell = (private / profile / SHELL).is_file()
    groups.append((ROOT / "profiles", [profile], custom_shell))
    for name in ("common", profile):
        if (private / name).is_dir():
            groups.append((private, [name], False))

    targets = {}
    commands = []
    for folder, packages, skip_shell in groups:
        cmd = ["stow", "--no-folding", "--dir", str(folder), "--target", str(HOME)]
        if skip_shell:
            cmd.append(r"--ignore=shell\.json$")
        commands.append(cmd + packages)
        for package in packages:
            base = folder / package
            for src in sorted(base.rglob("*")):
                rel = src.relative_to(base)
                if src.is_dir() or src.name == ".gitignore" or (skip_shell and rel == SHELL):
                    continue
                dst = HOME / rel
                if dst in targets:
                    raise SystemExit(f"Duplicate target {dst} in {base}")
                for parent in rel.parents:
                    path = HOME / parent
                    if path.is_symlink() or (path.exists() and not path.is_dir()):
                        raise SystemExit(f"Inspect non-directory or linked parent first: {path}")
                if dst.is_dir() and not dst.is_symlink():
                    raise SystemExit(f"Refusing to replace a directory: {dst}")
                targets[dst] = src
    return targets, commands


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--profile", required=True, choices=["desktop", "thinkpad"])
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--backup", action="store_true")
    args = parser.parse_args()
    targets, commands = plan(args.profile)
    conflicts, missing = [], []
    for dst, src in targets.items():
        if dst.is_symlink() and dst.resolve() == src:
            continue
        if os.path.lexists(dst):
            conflicts.append(dst)
            print("Replace after backup:", dst)
        else:
            missing.append(dst)
            if args.dry_run:
                print("Link:", dst)
    # Retire only the old link owned by this checkout.
    old = HOME / ".config/hypr/autostart.conf"
    if old.is_symlink() and old.resolve() == ROOT / "hypr/.config/hypr/autostart.conf":
        print("Retire old autostart link:", old)
        conflicts.append(old)
    print(f"{args.profile}: {len(missing)} new links, {len(conflicts)} paths to back up")
    if args.dry_run:
        return
    if conflicts and not args.backup:
        raise SystemExit("Nothing changed. Review --dry-run, then use --backup.")
    if not shutil.which("stow"):
        raise SystemExit("Install GNU Stow first.")
    saved = {}
    try:
        if conflicts:
            state = HOME / ".local/state/dotfiles/backups"
            state.mkdir(parents=True, exist_ok=True)
            backup = Path(tempfile.mkdtemp(prefix=datetime.now().strftime("%Y%m%d-%H%M%S-"), dir=state))
            print("Backup:", backup, flush=True)
            for dst in conflicts:
                path = backup / dst.relative_to(HOME)
                path.parent.mkdir(parents=True, exist_ok=True)
                dst.rename(path)
                saved[dst] = path
        for cmd in commands:
            subprocess.run(cmd, check=True, cwd=ROOT)
        for dst, src in targets.items():
            if not dst.is_symlink() or dst.resolve() != src:
                raise SystemExit(f"Stow skipped {dst}")
    except BaseException:
        for dst in missing + list(saved):
            if dst.is_symlink() and dst in targets and dst.resolve() == targets[dst]:
                dst.unlink()
        for dst, path in saved.items():
            if not os.path.lexists(dst):
                path.rename(dst)
        raise


if __name__ == "__main__":
    main()
