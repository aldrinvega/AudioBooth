#!/usr/bin/env python3
"""Turn the checkout into the iPhone-only sideload build (CI only, never committed).

- The AudioBooth target stops depending on, and embedding, the Watch app and the widget
  extension, so only AudioBooth.app is built.
- The app is signed with entitlements a free Apple ID can have: the app group only.
  CarPlay, NFC and iCloud key-value storage are left out.
- Local.xcconfig gives it its own bundle ID and the CONTRIBUTOR_BUILD flag, which turns
  off iCloud sync in code.

Usage: sideload_prep.py <repo root> <org identifier>
"""
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
org = sys.argv[2]
app = root / "AudioBooth"
project_file = app / "AudioBooth.xcodeproj" / "project.xcproj"

text = project_file.read_text(encoding="utf-8")
# Xcode writes trailing commas; strict JSON doesn't allow them.
project = json.loads(re.sub(r",(\s*[\]}])", r"\1", text))

target = next(t for t in project["targets"] if t["name"] == "AudioBooth")
dropped = [d["target"] if isinstance(d, dict) else d for d in target.get("dependencies", [])]
target["dependencies"] = []
target["build-phases"] = [
    p for p in target["build-phases"]
    if not (isinstance(p, dict) and p.get("kind") == "copy" and p.get("name", "").startswith("Embed"))
]


def drop_embed_memberships(node):
    """Products copied by the removed phases name them ("AudioBooth/copy/Embed ...")."""
    if isinstance(node, dict):
        members = node.get("target-membership")
        if isinstance(members, list):
            kept = [m for m in members if not (isinstance(m, dict)
                    and str(m.get("build-phase", "")).startswith("AudioBooth/copy/Embed"))]
            if kept:
                node["target-membership"] = kept
            else:
                del node["target-membership"]
        for value in node.values():
            drop_embed_memberships(value)
    elif isinstance(node, list):
        for value in node:
            drop_embed_memberships(value)


drop_embed_memberships(project)
settings = target["build-settings"]
for key in list(settings):
    if key.startswith("CODE_SIGN_ENTITLEMENTS"):
        del settings[key]
settings["TARGETED_DEVICE_FAMILY"] = "1,2"
settings["SUPPORTS_MACCATALYST"] = "NO"
project_file.write_text(json.dumps(project, indent=2) + "\n", encoding="utf-8")

(app / "Local.xcconfig").write_text(
    "DEVELOPMENT_TEAM =\n"
    f"ORG_IDENTIFIER = {org}\n"
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS = $(inherited) CONTRIBUTOR_BUILD\n",
    encoding="utf-8",
)

(root / "sideload.entitlements").write_text(
    """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.security.application-groups</key>
  <array>
    <string>group.me.jgrenier.audioBS</string>
  </array>
</dict>
</plist>
""",
    encoding="utf-8",
)

print("Dropped from the AudioBooth target:", ", ".join(dropped) or "nothing")
