"""Copy Downloads to the verified desktop volume, keeping the original as a backup."""
from datetime import datetime
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


def redirect(source, target, uuid):
    # Access the mount before querying it so systemd triggers the automount.
    with os.scandir(target.parent):
        pass
    mounted = subprocess.check_output(
        ["findmnt", "-rn", "-T", target.parent, "-o", "UUID"], text=True
    ).strip()
    if not uuid or mounted != uuid or target.is_symlink() or target.is_mount():
        raise SystemExit(f"Unexpected filesystem or link at {target}")
    if source.is_symlink():
        if source.resolve() != target or not target.is_dir():
            raise SystemExit(f"Inspect existing symlink first: {source}")
        return
    if source.exists() and (not source.is_dir() or source.is_mount()):
        raise SystemExit(f"Expected an ordinary directory at {source}")

    entries = list(source.iterdir()) if source.exists() else []
    conflicts = [target / p.name for p in entries if os.path.lexists(target / p.name)]
    if conflicts:
        raise SystemExit("Downloads unchanged. Resolve collisions first:\n" + "\n".join(map(str, conflicts)))
    if entries:
        size = int(subprocess.check_output(["du", "-sb", "--", source]).split()[0])
        if size > shutil.disk_usage(target.parent).free:
            raise SystemExit("Insufficient space for Downloads")

    target.mkdir(mode=0o700, exist_ok=True)
    backup = None
    if source.exists():
        with tempfile.TemporaryDirectory(dir=target) as stage:
            copy = Path(stage) / "copy"
            subprocess.run(["cp", "-a", "--", source, copy], check=True)
            subprocess.run(["diff", "-qr", "--no-dereference", source, copy], check=True)
            # No clobber even if a new name appeared during the copy.
            for item in list(copy.iterdir()):
                subprocess.run(["mv", "-nT", "--", item, target / item.name], check=True)
                if os.path.lexists(item):
                    raise SystemExit(f"New collision at {target / item.name}. Original Downloads retained.")
        prefix = datetime.now().strftime("Downloads.backup-%Y%m%d-%H%M%S-")
        backup = Path(tempfile.mkdtemp(dir=source.parent, prefix=prefix)) / source.name
        source.rename(backup)
        print("Original Downloads saved at", backup, flush=True)
    try:
        source.symlink_to(target, target_is_directory=True)
    except BaseException:
        if backup and not os.path.lexists(source):
            backup.rename(source)
        raise


if __name__ == "__main__":
    home = Path.home()
    expected = (home / ".config/dotfiles/icy-box-uuid").read_text().strip()
    redirect(home / "Downloads", Path("/mnt/icy-box/downloads"), expected)
