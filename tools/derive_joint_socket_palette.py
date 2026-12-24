"""Derive tucked joint colors/sizes from each final visible part texture."""
from pathlib import Path
import json,math
import numpy as np
from PIL import Image
R=Path(__file__).resolve().parents[1];O=R/'assets/characters/skeletons';p=O/'index.json';idx=json.loads(p.read_text())
for skin,data in idx['skins'].items():
 atlas=np.array(Image.open(O/f'{skin}.png').convert('RGBA'));density=float(data['pixel_scale']);bw=float(data['body_width'])
 for view in data['directions'].values():
  for n,a in view.items():
   if n in ['torso','head','pelvis']:continue
   x,y,w,h=a['rect'];im=atlas[y:y+h,x:x+w];rgb=im[im[:,:,3]>150,:3];mid=rgb[np.mean(rgb,axis=1)>42]
   if len(mid):c=np.median(mid,axis=0).astype(int);a['socket_color']='#%02x%02x%02x'%tuple(c.tolist())
   else:a['socket_color']='#77734c'
   poly=a.get('hit_polygon',[]);wid=(max(v[0] for v in poly)-min(v[0] for v in poly))/density if poly else w/density
   a['socket_radius']=round(max(2.2,min(wid*.34,bw*.11,max(3.0,math.hypot(*a['joint'])*.29))),2)
p.write_text(json.dumps(idx,separators=(',',':')))
print('Individual native joint socket palettes derived for all 22 character skins')
