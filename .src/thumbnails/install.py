"""Copy generated vehicle thumbnails into the addon's spawn icons.

The thumbnail window in game (ph2_thumbnail_studio, or Generate All) writes icons to
garrysmod/data/photon_v2/thumbnails/<profile>.png. A spawn icon is
materials/entities/<profile>.png in this addon. This script copies the ones you name.

    python .src/thumbnails/install.py --list
    python .src/thumbnails/install.py photon_sgm_fpiu20_bou_co_pd photon_sm_f150r18_az_dps
    python .src/thumbnails/install.py --new
    python .src/thumbnails/install.py --replace photon_sgm_fpiu20_bou_co_pd

An icon that already exists is only replaced with --replace. --new installs every generated
icon whose profile has no spawn icon yet. --dry-run shows what would be copied.

The game keeps a spawn icon's material for the whole session, so a replaced icon shows in
the spawn menu only after the game is restarted. A new one shows after a map change.
"""

import argparse
import shutil
import struct
import sys
from pathlib import Path

ADDON = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE = ADDON.parents[1] / "data" / "photon_v2" / "thumbnails"
TARGET = ADDON / "materials" / "entities"
# The thumbnail window writes 256 or 128 pixel icons (its Icon Size setting).
ICON_SIZES = {(256, 256), (128, 128)}
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def png_size(path):
    """The width and height of a PNG, or None if the file is not one."""
    with open(path, "rb") as handle:
        header = handle.read(24)
    if len(header) < 24 or header[:8] != PNG_SIGNATURE or header[12:16] != b"IHDR":
        return None
    return struct.unpack(">II", header[16:24])


def profile_name(argument):
    """A profile name from a name, a file name or a path."""
    name = Path(argument).name
    if name.lower().endswith(".png"):
        name = name[:-4]
    return name


def main():
    parser = argparse.ArgumentParser(
        description="Copy generated vehicle thumbnails into materials/entities/.",
        epilog="A replaced icon shows in the spawn menu only after the game is restarted.",
    )
    parser.add_argument("profiles", nargs="*", help="profile names (or .png files) to install")
    parser.add_argument("--new", action="store_true", help="install every generated icon whose profile has no spawn icon yet")
    parser.add_argument("--replace", action="store_true", help="replace spawn icons that already exist")
    parser.add_argument("--list", action="store_true", help="list the generated icons and whether each has a spawn icon")
    parser.add_argument("--dry-run", action="store_true", help="show what would be copied, and copy nothing")
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE, help="folder of generated icons (default: %(default)s)")
    args = parser.parse_args()

    source = args.source
    if not source.is_dir():
        print(f"No generated icons: {source} does not exist.", file=sys.stderr)
        return 1
    generated = sorted(path.stem for path in source.glob("*.png"))

    if args.list:
        for name in generated:
            state = "has a spawn icon" if (TARGET / f"{name}.png").exists() else "new"
            print(f"{name}  ({state})")
        print(f"{len(generated)} generated icons in {source}")
        return 0

    names = [profile_name(argument) for argument in args.profiles]
    if args.new:
        names += [name for name in generated if not (TARGET / f"{name}.png").exists()]
    names = list(dict.fromkeys(names))
    if not names and args.new:
        print("Every generated icon's profile already has a spawn icon.")
        return 0
    if not names:
        parser.print_usage()
        print("Name the profiles to install, or use --new or --list.", file=sys.stderr)
        return 1

    copied, refused = 0, 0
    for name in names:
        icon = source / f"{name}.png"
        target = TARGET / f"{name}.png"
        if not icon.exists():
            print(f"skip {name}: not generated ({icon} does not exist)")
            refused += 1
            continue
        size = png_size(icon)
        if size not in ICON_SIZES:
            print(f"skip {name}: not a 256x256 or 128x128 PNG ({size})")
            refused += 1
            continue
        if target.exists() and not args.replace:
            print(f"skip {name}: it already has a spawn icon (--replace to replace it)")
            refused += 1
            continue
        action = "replace" if target.exists() else "add"
        if args.dry_run:
            print(f"would {action} {target.relative_to(ADDON)}")
        else:
            TARGET.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(icon, target)
            print(f"{'replaced' if action == 'replace' else 'added'} {target.relative_to(ADDON)}")
        copied += 1

    verb = "Would copy" if args.dry_run else "Copied"
    print(f"{verb} {copied}, skipped {refused}.")
    if copied and not args.dry_run:
        print("A replaced icon shows in the spawn menu only after the game is restarted.")
    return 0 if refused == 0 else 2


if __name__ == "__main__":
    sys.exit(main())
