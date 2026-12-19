"""Re-export the validated editable R211T car with its canonical in-game UV channel."""
from pathlib import Path
import sys
import bpy

HERE=Path(__file__).parent
sys.path.insert(0,str(HERE.parent))
sys.path.insert(0,str(HERE))
from r211_export import export_glb
from steel_finish import atlas_leaf

if __name__=="__main__":
    parts=[part for part in bpy.context.scene.objects if part.type in {"MESH","EMPTY"}]
    destination=Path(sys.argv[sys.argv.index("--")+1])
    export_glb(destination,parts,leaf_filter=atlas_leaf,separate_serials=True,canonical_uv=True)
