"""Packs the mod into build/freestyle/, ready to copy into the game's mods folder."""

import os
import shutil
import zipfile

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, "src")
OUT = os.path.join(ROOT, "build", "freestyle")

os.makedirs(OUT, exist_ok=True)
with zipfile.ZipFile(os.path.join(OUT, "z_freestyle.iwd"), "w", zipfile.ZIP_DEFLATED) as iwd:
    for folder, _, files in sorted(os.walk(SRC)):
        for name in sorted(files):
            path = os.path.join(folder, name)
            iwd.write(path, os.path.relpath(path, SRC).replace(os.sep, "/"))

shutil.copyfile(os.path.join(ROOT, "effects", "mod.ff"), os.path.join(OUT, "mod.ff"))
print("Packed", OUT)
