"""Recover private settings from a trusted pre-profile revision of this repo."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("profile", choices=["desktop", "thinkpad"])
parser.add_argument("revision", help="Old dotfiles commit or branch")
args = parser.parse_args()
os.umask(0o077)


def old(path):
    return subprocess.check_output(
        ["git", "show", "--end-of-options", f"{args.revision}:{path}"], cwd=root, text=True
    )


def save(path, text):
    dst = root / "local" / path
    dst.parent.mkdir(parents=True, exist_ok=True)
    if os.path.lexists(dst):
        print("Keeping existing", dst)
        return
    with dst.open("x") as f:
        f.write(text)
    print("Saved", dst)


email = re.search(r"^\s*email\s*=\s*(\S+)", old("git/.config/git/config"), re.M)
if email:
    save("common/.config/git/identity.local", "[user]\n\temail = " + email[1] + "\n")

for app in ("CasaOS", "Paperless-ngx"):
    path = f".local/share/applications/{app}.desktop"
    launcher = old("webapps/" + path)
    launcher = re.sub(r'^Exec=omarchy-launch-webapp (http\S+)$', r'Exec=omarchy-launch-webapp "\1"', launcher, flags=re.M)
    save("common/" + path, launcher.replace(f"Comment={app}\n", ""))

service = re.search(r'ascii_downcase\) == "([^"]+)"', old("folio-plugins/network/servers"))
if service:
    save("common/.config/dotfiles/casaos-service", service[1] + "\n")

if args.profile == "desktop":
    script = old("scripts/setup-desktop-drives.sh")
    for key in ["WD_BLUE", "ICY_BOX"]:
        uuid = re.search(rf'^{key}_UUID="([0-9a-f-]+)"', script, re.M)
        if uuid:
            save("desktop/.config/dotfiles/" + key.lower().replace("_", "-") + "-uuid", uuid[1] + "\n")

shell = ".config/omarchy/shell.json"
# Recover just the private clock value. The selected profile owns idle and widgets.
previous = json.loads(old("omarchy/" + shell))
for item in previous["bar"]["layout"]["center"]:
    if item.get("id") == "omarchy.clock" and item.get("birthYear"):
        settings = json.loads((root / "profiles" / args.profile / shell).read_text())
        clock = next(w for w in settings["bar"]["layout"]["center"] if w["id"] == "omarchy.clock")
        clock["birthYear"] = item["birthYear"]
        save(args.profile + "/" + shell, json.dumps(settings, indent=2, ensure_ascii=False) + "\n")
        break
