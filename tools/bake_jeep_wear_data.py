"""Generate const vector masks from the authored wear-shapes JSON.
No runtime external files or procedural weapon functionality.
"""
from pathlib import Path
import json
root=Path(__file__).resolve().parents[1]
folder=root/'assets/vehicles/jeep_motion'
data=json.loads((folder/'wear_shapes.json').read_text())
out=['extends RefCounted','# Generated from wear_shapes.json; use tools/bake_jeep_wear_data.py']
for k,entries in data.items():
    out.append('const '+k.upper()+':=[')
    for it in entries:
        d=','.join(json.dumps(a)+':'+json.dumps(b) for a,b in it.items() if a!='poly')
        out.append('\t{'+d+',"poly":['+','.join('Vector2(%s,%s)'%(x,y) for x,y in it['poly'])+']},')
    out.append(']')
(folder/'wear_shapes.gd').write_text('\n'.join(out)+'\n')
