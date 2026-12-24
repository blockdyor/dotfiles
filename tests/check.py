"""Offline checks. Use temporary homes and mock external commands."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
os.chdir(root)
files = [Path(p) for p in subprocess.check_output(["git", "ls-files", "-z"]).decode().split("\0") if p]
credential_pattern = re.compile(
    rb"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY(?: BLOCK)?-----"
    rb"|(?:api_key|secret|token|password)\s*[:=]\s*[\"']?[\w./-]{8,}"
    rb"|gh[pousr]_[a-z0-9]{28}|github_pat_[a-z0-9_]{30,}|AKIA[A-Z0-9]{16}"
    rb"|https?://[^/\s]+@|sk-(?:proj-)?[a-z0-9_-]{30,}", re.I
)
shell = []
for p in files:
    data = p.read_bytes()
    if p.parts[0] == "local" or (b"\0" not in data and credential_pattern.search(data)):
        raise SystemExit(f"Check private material in {p}")
    if p.suffix == ".json":
        json.loads(data)
    if p.suffix == ".desktop":
        subprocess.run(["desktop-file-validate", p], check=True)
    if p.suffix == ".lua":
        subprocess.run(["luac", "-p", p], check=True)
    if p.suffix == ".sh" or p.name in (".bashrc", ".bash_profile") or data.startswith(b"#!/bin/bash"):
        subprocess.run(["bash", "-n", p], check=True)
    if (p.parent == Path("scripts") and p.suffix == ".sh") or data.startswith(b"#!/bin/sh\n"):
        shell.append(p)
subprocess.run(["shellcheck", "-S", "warning", *shell], check=True)


def check(home):
    repo = home / "dotfiles"
    for src in files:
        dest = repo / src
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dest)
    env = {"HOME": str(home), "PATH": str(home / "bin") + ":" + os.environ["PATH"]}

    def run(*cmd, success=True, stdin=""):
        result = subprocess.run(cmd, env=env, cwd=repo, text=True, capture_output=True, input=stdin)
        if (result.returncode == 0) != success:
            raise AssertionError((cmd, result.stdout, result.stderr))
        return result.stdout

    def restore(profile, *flags, **kwargs):
        return run("scripts/restore.sh", "--profile", profile, *flags, **kwargs)

    def fake(name, body):
        path = home / "bin" / name
        path.parent.mkdir(exist_ok=True)
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)
        return path

    bashrc = home / ".bashrc"
    bashrc.write_text("original")
    for suffix in (".bak", ".bak.42", "~", ".swp", ".swo"):
        (repo / ("shell/.bashrc" + suffix)).touch()
    preview = restore("desktop", "--dry-run", "--backup", "--setup")
    assert ".bashrc.bak" not in preview and "omarchy-fcitx5.service" in preview
    restore("desktop", success=False)
    assert bashrc.read_text() == "original" and not (home / ".config").exists()
    assert not (home / ".local").exists()
    fake("stow", "exit 1")
    restore("desktop", "--backup", success=False)
    assert bashrc.read_text() == "original"
    (home / "bin/stow").unlink()
    legacy = home / ".config/nvim/lua/plugins/example.lua"
    legacy.parent.mkdir(parents=True)
    legacy.symlink_to(repo / "nvim/.config/nvim/lua/plugins/example.lua")
    foreign = home / ".config/hypr/autostart.conf"
    foreign.parent.mkdir(parents=True)
    foreign.symlink_to(home / "unrelated")
    extra = repo / "shell/.temporary"
    extra.touch()
    assert "Retire managed link" in restore("desktop", "--dry-run")
    assert legacy.is_symlink()
    restore("desktop", "--backup")
    assert not legacy.is_symlink() and foreign.is_symlink()
    foreign.unlink()
    assert not list(home.glob(".bashrc?*"))
    extra.unlink()
    restore("desktop", success=False)
    assert (home / ".temporary").is_symlink()
    restore("desktop", "--backup")
    assert not (home / ".temporary").is_symlink()
    assert bashrc.is_symlink() and (home / ".config/git/config").is_symlink()
    assert any(p.read_text() == "original" for p in home.glob(".local/state/dotfiles/backups/*/.bashrc"))
    settings = home / ".config/omarchy/shell.json"
    assert json.loads(settings.read_text())["idle"]["lock"] == 999999
    restore("desktop")
    restore("thinkpad", "--backup")
    restore("thinkpad")
    assert json.loads(settings.read_text())["idle"]["lock"] == 600
    assert "1.25" in (home / ".config/hypr/monitors.lua").read_text()
    assert "natural_scroll = true" in (home / ".config/hypr/input.lua").read_text()
    private = repo / "local/desktop/.config/omarchy/shell.json"
    private.parent.mkdir(parents=True)
    private.write_text("{}")
    assert "WARNING" in restore("desktop", "--backup")
    assert settings.resolve() == private
    assert all(p.exists() for p in (home / ".config").rglob("*") if p.is_symlink())

    # A legacy desktop clock must never replace ThinkPad idle settings or widgets.
    run("git", "init", "-q")
    legacy_shell = repo / "omarchy/.config/omarchy/shell.json"
    old = {"bar": {"layout": {"center": [{"id": "omarchy.clock", "birthYear": 2000}]}},
           "idle": {"lock": 999999, "screensaver": 999999}}
    legacy_shell.write_text(json.dumps(old))
    for app in ("CasaOS", "Paperless-ngx"):
        (repo / f"webapps/.local/share/applications/{app}.desktop").write_text("Exec=example")
    run("git", "add", ".")
    run("git", "-c", "user.name=Test", "-c", "user.email=test@example.org", "commit", "--no-gpg-sign", "-qm", "Legacy")
    legacy_shell.unlink()
    for app in ("CasaOS", "Paperless-ngx"):
        (repo / f"webapps/.local/share/applications/{app}.desktop").unlink()
    migrate = ("python3", "scripts/migrate-local.py")
    run(*migrate, "desktop", "HEAD")
    assert private.read_text() == "{}"
    private.unlink()
    for profile in ("desktop", "thinkpad"):
        run(*migrate, profile, "HEAD")
        restore(profile, "--backup")
        actual = json.loads(settings.read_text())
        assert actual["bar"]["layout"]["center"][0].pop("birthYear") == 2000
        assert actual == json.loads((repo / f"profiles/{profile}/.config/omarchy/shell.json").read_text())

    def snapshot():
        return {p.name: p.read_bytes() for p in (repo / "packages").glob("*.txt")}

    plugin = home / ".config/omarchy/plugins/example"
    subprocess.run(["git", "init", "-q", plugin], env=env, check=True)
    subprocess.run(["git", "-C", plugin, "remote", "add", "origin", "https://example.org/plugin.git"], env=env, check=True)
    # Keep mock prompts independent of changes to the real package lists.
    (repo / "packages/omarchy-plugins.txt").write_text("https://example.org/upd8.git\n")
    (repo / "packages/flatpaks.txt").write_text("user flathub app.test\n")
    # Simulate the confirmation on the original stdin, then a repeat installation.
    (plugin / "manifest.json").write_text("{}")
    fake("omarchy", """echo "$*" >> "$HOME/actions"
if [ "$1" = plugin ]; then read -r answer && [ "$answer" = yes ]; fi""")
    fake("flatpak", 'echo "$*" >> "$HOME/actions"')
    actions = home / "actions"
    run("scripts/install-packages.sh", "desktop", stdin="no\n", success=False)
    assert "install -y" not in actions.read_text()
    actions.write_text("")
    run("scripts/install-packages.sh", "desktop", stdin="yes\n")
    assert "plugin add" in actions.read_text() and "install -y" in actions.read_text()
    assert "tailscale" not in actions.read_text()
    url = (repo / "packages/omarchy-plugins.txt").read_text().strip()
    run("git", "-C", plugin, "remote", "set-url", "origin", url)
    actions.write_text("")
    run("scripts/install-packages.sh", "thinkpad")
    assert "plugin add" not in actions.read_text() and "install -y" in actions.read_text()
    assert "hypridle tailscale" in actions.read_text()
    before = snapshot()
    fake("pacman", 'if [ "$1" = -Qqen ]; then exit 2; fi; echo example')
    fake("flatpak", 'printf "app.test\\tflathub\\tuser\\n"')
    run("scripts/export-lists.sh", success=False)
    assert snapshot() == before
    fake("pacman", 'printf "example\\nhypridle\\ntailscale\\n"')
    fake("flatpak", "exit 2")
    run("scripts/export-lists.sh", success=False)
    assert snapshot() == before
    fake("flatpak", "exit 0")
    run("scripts/export-lists.sh", success=False)
    assert snapshot() == before
    fake("flatpak", 'printf "app.test\\tflathub\\tuser\\n"')
    run("scripts/export-lists.sh")
    assert snapshot()["pkglist-official.txt"] == b"example\n"
    assert snapshot()["flatpaks.txt"] == b"user flathub app.test\n"

    # Exercise only the unprivileged transfer, with the volume identity mocked.
    source = home / "Downloads"
    target = home / "drive/downloads"
    source.mkdir()
    target.mkdir(parents=True)
    (source / "unique").write_text("original")
    (source / ".duplicate").write_text("local")
    (target / ".duplicate").write_text("external")
    transfer = ("python3", "-c", "from pathlib import Path; from scripts.downloads import redirect; "
                "h = Path.home(); redirect(h/'Downloads', h/'drive/downloads', 'expected')")
    fake("findmnt", "echo expected")
    run(*transfer, success=False)
    assert (target / ".duplicate").read_text() == "external" and not (target / "unique").exists()
    assert (source / ".duplicate").read_text() == "local"
    (target / ".duplicate").unlink()
    fake("findmnt", "echo wrong")
    run(*transfer, success=False)
    fake("findmnt", "echo expected")
    copier = fake("cp", "exit 1")
    run(*transfer, success=False)
    copier.unlink()
    assert not source.is_symlink() and not list(target.iterdir())
    run(*transfer)
    run(*transfer)
    assert source.is_symlink() and source.resolve() == target
    assert (target / ".duplicate").read_text() == "local"
    backups = list(home.glob("Downloads.backup-*/Downloads"))
    assert len(backups) == 1 and (backups[0] / "unique").read_text() == "original"


with tempfile.TemporaryDirectory() as temp:
    check(Path(temp))
print("Syntax, launchers, credential patterns, profiles, migration, links, packages and Downloads passed.")
