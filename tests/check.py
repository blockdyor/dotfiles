"""Offline checks. Exercise only file linking and mocked package queries."""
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

    def run(*cmd, success=True):
        result = subprocess.run(cmd, env=env, cwd=repo, text=True, capture_output=True)
        if (result.returncode == 0) != success:
            raise AssertionError((cmd, result.stdout, result.stderr))

    def restore(profile, *flags, **kwargs):
        run("scripts/restore.sh", "--profile", profile, *flags, **kwargs)

    def fake(name, body):
        path = home / "bin" / name
        path.parent.mkdir(exist_ok=True)
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)
        return path

    bashrc = home / ".bashrc"
    bashrc.write_text("original")
    restore("desktop", "--dry-run", "--backup", "--setup")
    restore("desktop", success=False)
    assert bashrc.read_text() == "original" and not (home / ".config").exists()
    assert not (home / ".local").exists()
    fake("stow", "exit 1")
    restore("desktop", "--backup", success=False)
    assert bashrc.read_text() == "original"
    (home / "bin/stow").unlink()
    restore("desktop", "--backup")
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
    restore("desktop", "--backup")
    assert settings.resolve() == private
    assert all(p.exists() for p in (home / ".config").rglob("*") if p.is_symlink())

    def snapshot():
        return {p.name: p.read_bytes() for p in (repo / "packages").glob("*.txt")}

    plugin = home / ".config/omarchy/plugins/example"
    subprocess.run(["git", "init", "-q", plugin], env=env, check=True)
    subprocess.run(["git", "-C", plugin, "remote", "add", "origin", "https://example.org/plugin.git"], env=env, check=True)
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


with tempfile.TemporaryDirectory() as temp:
    check(Path(temp))
print("Syntax, launchers, credential patterns, both profiles, backups and exports passed.")
