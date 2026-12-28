#!/usr/bin/env python3
"""
Cross-platform helper for the cat-cursor-customizer AI Skill.
Reads/writes CatCursor's live hot-reloading custom-coats.json on macOS and Windows,
and invokes CatCursor's built-in `--preview-custom` renderer when available.
"""

import argparse
import json
import os
import platform
import re
import subprocess
import sys
from pathlib import Path

HEX_RE = re.compile(r"^#?[0-9a-fA-F]{6}$")


def get_config_path() -> Path:
    override = os.environ.get("CATCURSOR_CUSTOM_COATS")
    if override:
        return Path(override).expanduser()
    system = platform.system()
    if system == "Windows":
        appdata = os.environ.get("APPDATA") or str(Path.home() / "AppData" / "Roaming")
        return Path(appdata) / "CatCursor" / "custom-coats.json"
    return Path.home() / "Library" / "Application Support" / "CatCursor" / "custom-coats.json"


def norm_hex(val, default=None):
    if val is None or val == "":
        return default
    s = str(val).strip()
    if not HEX_RE.match(s):
        raise ValueError(f"Invalid hex color: {val!r} (expected #RRGGBB)")
    return ("#" + s.lstrip("#")).upper()


def clamp_float(val, lo, hi, default):
    if val is None:
        return default
    return max(lo, min(hi, float(val)))


def sanitize_profile(raw: dict) -> dict:
    pid = re.sub(r"[^a-zA-Z0-9_-]+", "-", str(raw.get("id") or "my-cat").strip()).strip("-").lower()
    if not pid:
        pid = "my-cat"
    name = str(raw.get("name") or pid).strip()[:20]

    profile = {
        "id": pid,
        "name": name,
        "furHex": norm_hex(raw.get("furHex"), "#A18D76"),
        "rimHex": norm_hex(raw.get("rimHex"), "#524538"),
        "eyeHex": norm_hex(raw.get("eyeHex"), "#F5EDC8"),
        "rightEyeHex": norm_hex(raw.get("rightEyeHex"), None),
        "lidHex": norm_hex(raw.get("lidHex"), "#2E261E"),
        "pupilHex": norm_hex(raw.get("pupilHex"), None) if "pupilHex" in raw else "#18130E",
        "mouthHex": norm_hex(raw.get("mouthHex"), "#A64B58"),
        "stickerHex": norm_hex(raw.get("stickerHex"), "#F6F6F3"),
        "voicePitch": round(clamp_float(raw.get("voicePitch"), 0.72, 1.38, 1.0), 3),
        "stripeHex": norm_hex(raw.get("stripeHex"), None),
        "whiteMarkings": None,
        "patches": None,
    }

    for key, allowed in {
        "proportion": ("slim", "classic", "round"),
        "faceShape": ("natural", "pointed", "round", "bun"),
        "furLength": ("short", "long"),
        "personality": ("calm", "gentle", "lively"),
    }.items():
        if key in raw and raw[key] is not None:
            if raw[key] not in allowed:
                raise ValueError(f"{key} must be one of {allowed}")
            profile[key] = raw[key]

    wm = raw.get("whiteMarkings")
    if isinstance(wm, dict):
        profile["whiteMarkings"] = {
            "colorHex": norm_hex(wm.get("colorHex"), "#FAF8F4"),
            "belly": bool(wm.get("belly", True)),
            "bellyScale": round(clamp_float(wm.get("bellyScale"), 0.3, 1.8, 1.0), 2),
            "chestBib": bool(wm.get("chestBib", True)),
            "chestScale": round(clamp_float(wm.get("chestScale"), 0.3, 1.8, 1.0), 2),
            "muzzle": bool(wm.get("muzzle", True)),
            "muzzleScale": round(clamp_float(wm.get("muzzleScale"), 0.3, 1.8, 1.0), 2),
            "noseBlaze": bool(wm.get("noseBlaze", False)),
            "socks": bool(wm.get("socks", True)),
            "sockHeight": round(clamp_float(wm.get("sockHeight"), 0.12, 0.75, 0.36), 2),
        }

    pt = raw.get("patches")
    if isinstance(pt, dict):
        side = str(pt.get("cheekPatchSide") or "left").lower()
        if side not in ("left", "right", "both"):
            side = "left"
        profile["patches"] = {
            "earLeftHex": norm_hex(pt.get("earLeftHex"), None),
            "earRightHex": norm_hex(pt.get("earRightHex"), None),
            "faceMaskHex": norm_hex(pt.get("faceMaskHex"), None),
            "faceMaskScale": round(clamp_float(pt.get("faceMaskScale"), 0.4, 1.5, 1.0), 2),
            "tailTipHex": norm_hex(pt.get("tailTipHex"), None),
            "saddleHex": norm_hex(pt.get("saddleHex"), None),
            "cheekPatchHex": norm_hex(pt.get("cheekPatchHex"), None),
            "cheekPatchSide": side,
            "mouthPatchHex": norm_hex(pt.get("mouthPatchHex"), None),
            "mouthPatchScale": round(clamp_float(pt.get("mouthPatchScale"), 0.5, 1.6, 1.0), 2),
            "noseHex": norm_hex(pt.get("noseHex"), None),
        }

    return profile


def load_doc(path: Path) -> dict:
    if not path.exists():
        return {"activeCustomId": None, "profiles": []}
    data = json.loads(path.read_text(encoding="utf-8-sig"))
    if isinstance(data, dict) and isinstance(data.get("profiles"), list):
        return data
    if isinstance(data, dict) and data.get("id") and data.get("furHex"):
        return {"activeCustomId": data["id"], "profiles": [data]}
    raise ValueError(f"Unrecognized coat file, left unchanged: {path}")


def save_doc(path: Path, doc: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    tmp.replace(path)


def find_catcursor_binary() -> Path | None:
    repo_root = Path(__file__).resolve().parents[3]
    override = os.environ.get("NEKOCURSOR_BINARY")
    candidates = [Path(override).expanduser()] if override else []
    if platform.system() == "Windows":
        candidates.extend([
            repo_root / "windows" / "bin" / "NekoCursor-v1.3.0-Windows-x64.exe",
            Path.home() / "Downloads" / "NekoCursor-v1.3.0" / "NekoCursor-v1.3.0-Windows-x64.exe",
            repo_root / "CatCursor-v1.0.0-Windows-x64.exe",
            repo_root / "windows" / "bin" / "CatCursor.exe",
            Path(os.environ.get("LOCALAPPDATA", "")) / "Programs" / "CatCursor" / "CatCursor.exe",
        ])
    else:
        candidates.extend([
            Path("/Applications/NekoCursor.app/Contents/MacOS/CatCursor"),
            Path.home() / "Applications" / "NekoCursor.app" / "Contents/MacOS" / "CatCursor",
            repo_root / "build" / "NekoCursor.app" / "Contents/MacOS" / "CatCursor",
            Path("/Applications/CatCursor.app/Contents/MacOS/CatCursor"),
            Path.home() / "Applications" / "CatCursor.app" / "Contents/MacOS/CatCursor",
            repo_root / "build" / "CatCursor.app" / "Contents/MacOS/CatCursor",
        ])
    for c in candidates:
        if c.exists() and c.is_file():
            return c
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Apply or manage NekoCursor custom cat coats.")
    parser.add_argument("--list", action="store_true", help="List saved custom coats")
    parser.add_argument("--activate", metavar="ID", help="Activate an existing custom coat by ID")
    parser.add_argument("--delete", metavar="ID", help="Delete a custom coat by ID")
    parser.add_argument("--json", dest="json_str", help="Inline JSON string of a CustomCatProfile")
    parser.add_argument("--json-file", help="Path to a JSON file containing a CustomCatProfile")
    parser.add_argument("--preview-out", help="Optional PNG output path for a 6-pose preview sheet")
    args = parser.parse_args()

    cfg_path = get_config_path()
    doc = load_doc(cfg_path)
    # Read old profiles without exposing retired controls or losing their markings.
    for existing in doc["profiles"]:
        existing.pop("legLength", None)
        if existing.get("proportion") in ("plump", "mochi"):
            existing["proportion"] = "round"

    if args.list:
        print(json.dumps({"configPath": str(cfg_path), **doc}, ensure_ascii=False, indent=2))
        return 0

    if args.activate:
        ids = [p.get("id") for p in doc["profiles"]]
        if args.activate not in ids:
            print(f"Error: custom coat '{args.activate}' not found. Available: {ids}", file=sys.stderr)
            return 1
        doc["activeCustomId"] = args.activate
        save_doc(cfg_path, doc)
        print(f"Activated custom coat '{args.activate}' in {cfg_path}")
        return 0

    if args.delete:
        before = len(doc["profiles"])
        doc["profiles"] = [p for p in doc["profiles"] if p.get("id") != args.delete]
        if doc.get("activeCustomId") == args.delete:
            doc["activeCustomId"] = doc["profiles"][0]["id"] if doc["profiles"] else None
        save_doc(cfg_path, doc)
        print(f"Deleted '{args.delete}' ({before} -> {len(doc['profiles'])}) in {cfg_path}")
        return 0

    raw_payload = None
    if args.json_str:
        raw_payload = json.loads(args.json_str)
    elif args.json_file:
        raw_payload = json.loads(Path(args.json_file).read_text(encoding="utf-8"))
    else:
        parser.print_help()
        return 1

    if "legLength" in raw_payload:
        raise ValueError("legLength is no longer supported")

    # Keep existing markings when the user requests only a shape change.
    pid = sanitize_profile(raw_payload)["id"]
    merged = next((dict(p) for p in doc["profiles"] if p.get("id") == pid), {})
    for key, value in raw_payload.items():
        if key in ("patches", "whiteMarkings") and isinstance(value, dict):
            value = {**(merged.get(key) or {}), **value}
        merged[key] = value
    profile = sanitize_profile(merged)
    profiles = [p for p in doc["profiles"] if p.get("id") != profile["id"]]
    profiles.append(profile)
    doc["profiles"] = profiles
    doc["activeCustomId"] = profile["id"]
    save_doc(cfg_path, doc)
    print(f"Saved & activated '{profile['name']}' (id={profile['id']}) -> {cfg_path}")

    if args.preview_out:
        bin_path = find_catcursor_binary()
        if bin_path is None:
            print("Warning: NekoCursor app binary not found; skipped preview PNG generation.", file=sys.stderr)
        else:
            out_path = Path(args.preview_out).expanduser().resolve()
            out_path.parent.mkdir(parents=True, exist_ok=True)
            subprocess.run(
                [str(bin_path), "--preview-custom", str(cfg_path), str(out_path)],
                check=True,
            )
            print(f"Rendered 6-pose preview -> {out_path}")

    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (ValueError, TypeError, OSError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        raise SystemExit(1)
