"""python3 art/ui/build.py /tmp/ui [Name ...]   renders the pictures. SAMPLES=16 for drafts."""
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
import kit

folder, only = sys.argv[1], sys.argv[2:]
os.makedirs(folder, exist_ok=True)
import icons

try:
    import pieces
except ImportError:
    pass
kit.stage(int(os.environ.get("SAMPLES", 48)))
for name in kit.PICTURES:
    if not only or name in only:
        kit.shoot(name, folder)
