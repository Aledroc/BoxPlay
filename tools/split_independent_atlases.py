"""Pack the new independent limbs separately; preserve previous optimized
reference atlas exactly and avoid converting its indexed PNG to RGBA.
Run after draw_independent_limb_art.py while the appended pixels exist.
"""
import json,subprocess,hashlib
from pathlib import Path
from PIL import Image
R=Path(__file__).resolve().parents[1];O=R/'assets/characters/skeletons';I=O/'index.json';idx=json.loads(I.read_text());total=0
for skin,data in idx['skins'].items():
 p=O/f'{skin}.png';full=Image.open(p).convert('RGBA');out=Image.new('RGBA',(1024,4096));x=y=3;row=0;packed={}
 for pose in data['directions'].values():
  for info in pose.values():
   if 'independent_rect' not in info:continue
   old=tuple(info['independent_rect']);i,j,w,h=old
   if old not in packed:
    if x+w+6>out.width:x=3;y+=row+6;row=0
    assert y+h+6<out.height
    cell=full.crop((i,j,i+w,j+h));out.alpha_composite(cell,(x,y));assert cell.tobytes()==out.crop((x,y,x+w,y+h)).tobytes();packed[old]=[x,y,w,h];x+=w+6;row=max(row,h)
   info['independent_rect']=packed[old]
 q=O/f'{skin}_limbs.png';out.crop((0,0,out.width,y+row+4)).save(q,optimize=True);total+=q.stat().st_size
 # The base retains the byte-identical previously optimized 8-bit atlas.
 base=subprocess.check_output(['git','show','HEAD:'+str(p.relative_to(R))],cwd=R);p.write_bytes(base)
 data['limb_atlas']='res://assets/characters/skeletons/'+q.name;data.pop('independent_base_h',None)
 print(skin, q.stat().st_size)
I.write_text(json.dumps(idx,separators=(',',':')));print('new independent atlases bytes:',total)
