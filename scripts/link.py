"""Plan file conflicts first, then let GNU Stow create the links."""
import argparse
from datetime import datetime
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HOME = Path.home()
SHARED = "hypr omarchy shell git terminals tools nvim webapps".split()
SHELL = Path(".config/omarchy/shell.json")


# Applied to the same relative paths by Python and Stow, including private packages.
IGNORE = r"(^|/)(.*(~|\.bak(\..*)?|\.sw[op]|\.keep)|\.DS_Store|__pycache__|\.git(ignore)?|\.env(\..*)?)$"
STATE = HOME / ".local/state/dotfiles"
MANIFEST = STATE / "links.json"


def retired_links(targets):
    # The static list covers upgrades from before the first saved manifest.
    sources = (ROOT / "scripts/retired-links.txt").read_text().splitlines()
    if MANIFEST.exists():
        sources.extend(json.loads(MANIFEST.read_text()))
    for name in sorted(set(sources)):
        path = Path(name)
        if path.is_absolute() or ".." in path.parts or len(path.parts) < 2:
            raise SystemExit(f"Invalid managed path: {name}")
        package = path.parts[0]
        if package not in SHARED + ["local", "profiles"]:
            continue
        depth = 2 if package in ("local", "profiles") else 1
        rel = Path(*path.parts[depth:])
        dst = HOME / rel
        if dst in targets or not rel.parts or dst.parent.resolve() != dst.parent:
            continue
        # Compare the direct link, never a chain through somebody else's symlink.
        if dst.is_symlink() and os.path.abspath(dst.parent / dst.readlink()) == str(ROOT / path):
            yield dst


def remember(targets):
    sources = sorted(str(src.relative_to(ROOT)) for src in targets.values())
    if MANIFEST.exists() and json.loads(MANIFEST.read_text()) == sources:
        return
    STATE.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=STATE, delete=False) as tmp:
        json.dump(sources, tmp)
    os.replace(tmp.name, MANIFEST)


def plan(profile):
    groups = [(ROOT, SHARED, False)]
    private = ROOT / "local"
    custom_shell = (private / profile / SHELL).is_file()
    if custom_shell:
        layout = json.loads((private / profile / SHELL).read_text())
        print(f"Private shell.json overrides the entire {profile} layout. Idle settings: {layout.get('idle')}")
        public = json.loads((ROOT / "profiles" / profile / SHELL).read_text())
        if layout.get("idle") != public.get("idle"):
            print("WARNING: Private idle timers differ from the selected profile. Review before continuing.")
    groups.append((ROOT / "profiles", [profile], custom_shell))
    for name in ("common", profile):
        if (private / name).is_dir():
            groups.append((private, [name], False))

    targets = {}
    commands = []
    for folder, packages, skip_shell in groups:
        cmd = ["stow", "--no-folding", f"--ignore={IGNORE}", "--dir", str(folder), "--target", str(HOME)]
        if skip_shell:
            cmd.append(r"--ignore=shell\.json$")
        commands.append(cmd + packages)
        for package in packages:
            base = folder / package
            for src in sorted(base.rglob("*")):
                rel = src.relative_to(base)
                if src.is_dir() or any(re.search(IGNORE, part) for part in rel.parts) or (skip_shell and rel == SHELL):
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
    for old in retired_links(targets):
        print("Retire managed link:", old)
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
            state = STATE / "backups"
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
        remember(targets)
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
